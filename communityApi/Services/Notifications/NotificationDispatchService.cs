using Community.Api.Data;
using Community.Api.Models.Notifications;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Services.Notifications;

public sealed class NotificationDispatchService(
    ApplicationDbContext db,
    NotificationAudienceService audienceService,
    NotificationScheduleCalculator scheduleCalculator,
    FcmPushService fcmPushService,
    ILogger<NotificationDispatchService> logger)
{
    public async Task PlanUpcomingExecutionsAsync(CancellationToken ct)
    {
        var utcNow = DateTime.UtcNow;
        var planUntil = utcNow.AddDays(14);

        var campaigns = await db.NotificationCampaigns
            .Where(c =>
                c.Status == NotificationStatuses.Scheduled ||
                c.Status == NotificationStatuses.Published)
            .ToListAsync(ct);

        foreach (var campaign in campaigns)
        {
            if (campaign.ScheduleType == NotificationScheduleTypes.Immediate)
                continue;

            var existingKeys = await db.NotificationScheduleExecutions
                .Where(e => e.CampaignId == campaign.Id)
                .Select(e => e.OccurrenceKey)
                .ToListAsync(ct);

            var planned = scheduleCalculator.PlanOccurrences(
                campaign, utcNow, planUntil, existingKeys);

            foreach (var (key, when) in planned)
            {
                db.NotificationScheduleExecutions.Add(new NotificationScheduleExecution
                {
                    CampaignId = campaign.Id,
                    OccurrenceKey = key,
                    ScheduledForUtc = when,
                    Status = NotificationExecutionStatuses.Pending,
                });
            }

            if (planned.Count > 0)
                await db.SaveChangesAsync(ct);
        }
    }

    public async Task ProcessDueExecutionsAsync(CancellationToken ct)
    {
        var utcNow = DateTime.UtcNow;

        var due = await db.NotificationScheduleExecutions
            .Include(e => e.Campaign)
            .Where(e =>
                e.Status == NotificationExecutionStatuses.Pending &&
                e.ScheduledForUtc <= utcNow)
            .OrderBy(e => e.ScheduledForUtc)
            .Take(20)
            .ToListAsync(ct);

        foreach (var execution in due)
        {
            await ProcessExecutionAsync(execution, ct);
        }
    }

    public async Task ProcessExecutionAsync(
        NotificationScheduleExecution execution,
        CancellationToken ct)
    {
        var campaign = execution.Campaign;
        if (campaign.Status is NotificationStatuses.Paused
            or NotificationStatuses.Cancelled
            or NotificationStatuses.Draft)
        {
            execution.Status = NotificationExecutionStatuses.Skipped;
            execution.FailureReason = $"Campaign status is {campaign.Status}.";
            execution.CompletedAtUtc = DateTime.UtcNow;
            await db.SaveChangesAsync(ct);
            return;
        }

        // Optimistic claim
        execution.Status = NotificationExecutionStatuses.Processing;
        execution.StartedAtUtc = DateTime.UtcNow;
        execution.AttemptCount += 1;
        try
        {
            await db.SaveChangesAsync(ct);
        }
        catch (DbUpdateConcurrencyException)
        {
            return;
        }

        try
        {
            var audience = AudienceConfig.Parse(campaign.TargetAudienceConfigurationJson);
            var devices = await audienceService.ResolveDevicesAsync(audience, ct);

            foreach (var device in devices)
            {
                await DeliverToDeviceAsync(campaign, execution, device, ct);
            }

            // Also deliver a broadcast inbox row for devices that registered without tokens
            // already covered above. If no devices, still mark completed.
            execution.Status = NotificationExecutionStatuses.Completed;
            execution.CompletedAtUtc = DateTime.UtcNow;

            await UpdateCampaignAfterExecutionAsync(campaign, ct);
            await db.SaveChangesAsync(ct);
        }
        catch (Exception ex)
        {
            logger.LogError(ex, "Execution {Id} failed for campaign {CampaignId}",
                execution.Id, campaign.Id);
            execution.Status = NotificationExecutionStatuses.Failed;
            execution.FailureReason = ex.Message.Length > 500 ? ex.Message[..500] : ex.Message;
            execution.CompletedAtUtc = DateTime.UtcNow;
            campaign.LastError = execution.FailureReason;
            if (campaign.Status == NotificationStatuses.Publishing)
                campaign.Status = NotificationStatuses.Failed;
            await db.SaveChangesAsync(ct);
        }
    }

    async Task DeliverToDeviceAsync(
        NotificationCampaign campaign,
        NotificationScheduleExecution execution,
        DevicePushToken device,
        CancellationToken ct)
    {
        var already = await db.DeviceNotifications.AnyAsync(n =>
            n.DeviceId == device.DeviceId &&
            n.CampaignId == campaign.Id &&
            n.ScheduleExecutionId == execution.Id, ct);
        if (already)
            return;

        db.DeviceNotifications.Add(new DeviceNotification
        {
            DeviceId = device.DeviceId,
            CampaignId = campaign.Id,
            ScheduleExecutionId = execution.Id,
            Title = campaign.Title,
            Message = campaign.Message,
            FullDescription = campaign.FullDescription,
            Category = campaign.Category,
            ImageUrl = campaign.ImageUrl,
            DeepLink = campaign.DeepLink,
            ActionLabel = campaign.ActionLabel,
            IsRead = false,
            CreatedAtUtc = DateTime.UtcNow,
        });

        var delivery = new NotificationDelivery
        {
            CampaignId = campaign.Id,
            ScheduleExecutionId = execution.Id,
            DeviceId = device.DeviceId,
            Provider = "Fcm",
            DeliveryStatus = NotificationDeliveryStatuses.Queued,
            AttemptCount = 1,
            LastAttemptAtUtc = DateTime.UtcNow,
            CreatedAtUtc = DateTime.UtcNow,
        };

        var push = await fcmPushService.SendAsync(
            device.FcmToken,
            campaign.Title,
            campaign.Message,
            new Dictionary<string, string>
            {
                ["campaignId"] = campaign.Id.ToString(),
                ["deepLink"] = campaign.DeepLink ?? "official_updates",
                ["category"] = campaign.Category,
            },
            ct);

        if (!push.ProviderConfigured)
        {
            delivery.DeliveryStatus = NotificationDeliveryStatuses.SkippedNoProvider;
            delivery.FailureReason = push.Error;
        }
        else if (push.Accepted)
        {
            delivery.DeliveryStatus = NotificationDeliveryStatuses.SentToProvider;
            delivery.ProviderMessageId = push.ProviderMessageId;
            delivery.DeliveredAtUtc = DateTime.UtcNow;
        }
        else
        {
            delivery.DeliveryStatus = NotificationDeliveryStatuses.Failed;
            delivery.FailureReason = push.Error;
            if (IsInvalidToken(push.Error))
            {
                device.IsActive = false;
                device.UpdatedAtUtc = DateTime.UtcNow;
                db.DevicePushTokens.Update(device);
            }
        }

        db.NotificationDeliveries.Add(delivery);
        await db.SaveChangesAsync(ct);
    }

    async Task UpdateCampaignAfterExecutionAsync(
        NotificationCampaign campaign,
        CancellationToken ct)
    {
        if (campaign.ScheduleType == NotificationScheduleTypes.Immediate ||
            campaign.ScheduleType == NotificationScheduleTypes.OneTime)
        {
            campaign.Status = NotificationStatuses.Completed;
            campaign.UpdatedAtUtc = DateTime.UtcNow;
            return;
        }

        if (campaign.Status == NotificationStatuses.Publishing)
            campaign.Status = NotificationStatuses.Published;

        campaign.UpdatedAtUtc = DateTime.UtcNow;

        if (campaign.EndDateTimeUtc is DateTime end &&
            DateTime.UtcNow > DateTime.SpecifyKind(end, DateTimeKind.Utc))
        {
            var pending = await db.NotificationScheduleExecutions.AnyAsync(e =>
                e.CampaignId == campaign.Id &&
                (e.Status == NotificationExecutionStatuses.Pending ||
                 e.Status == NotificationExecutionStatuses.Processing), ct);
            if (!pending)
                campaign.Status = NotificationStatuses.Completed;
        }
    }

    static bool IsInvalidToken(string? error) =>
        error is not null &&
        (error.Contains("UNREGISTERED", StringComparison.OrdinalIgnoreCase) ||
         error.Contains("INVALID_ARGUMENT", StringComparison.OrdinalIgnoreCase) ||
         error.Contains("not found", StringComparison.OrdinalIgnoreCase));
}
