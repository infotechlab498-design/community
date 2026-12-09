using Community.Api.Data;
using Community.Api.Models.Notifications;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Services.Notifications;

public sealed class NotificationCampaignService(
    ApplicationDbContext db,
    NotificationDispatchService dispatchService,
    FcmPushService fcmPushService)
{
    public const int MaxTitleLength = 120;
    public const int MaxMessageLength = 240;

    public async Task<NotificationCampaign> CreateDraftAsync(
        SaveCampaignInput input,
        int adminId,
        CancellationToken ct)
    {
        ValidateContent(input);
        ValidateDeepLink(input.DeepLink);

        var campaign = new NotificationCampaign
        {
            Title = input.Title.Trim(),
            Message = input.Message.Trim(),
            FullDescription = TrimOrNull(input.FullDescription, 8000),
            Category = string.IsNullOrWhiteSpace(input.Category) ? "General" : input.Category.Trim(),
            TemplateId = input.TemplateId,
            ImageUrl = TrimOrNull(input.ImageUrl, 1000),
            ThumbnailUrl = TrimOrNull(input.ThumbnailUrl, 1000),
            ActionLabel = TrimOrNull(input.ActionLabel, 60),
            DeepLink = TrimOrNull(input.DeepLink, 200),
            RelatedEntityType = TrimOrNull(input.RelatedEntityType, 60),
            RelatedEntityId = TrimOrNull(input.RelatedEntityId, 80),
            Status = NotificationStatuses.Draft,
            ScheduleType = NormalizeScheduleType(input.ScheduleType),
            StartDateTimeUtc = input.StartDateTimeUtc,
            EndDateTimeUtc = input.EndDateTimeUtc,
            Timezone = string.IsNullOrWhiteSpace(input.Timezone)
                ? NotificationScheduleCalculator.DefaultTimezone
                : input.Timezone.Trim(),
            RecurrenceConfigurationJson = input.Recurrence?.ToJson(),
            TargetAudienceConfigurationJson = (input.Audience ?? new AudienceConfig()).ToJson(),
            CreatedByAdminId = adminId,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
        };

        db.NotificationCampaigns.Add(campaign);
        await db.SaveChangesAsync(ct);
        return campaign;
    }

    public async Task<NotificationCampaign?> UpdateDraftAsync(
        int id,
        SaveCampaignInput input,
        CancellationToken ct)
    {
        var campaign = await db.NotificationCampaigns.FirstOrDefaultAsync(c => c.Id == id, ct);
        if (campaign is null)
            return null;

        if (campaign.Status is not (NotificationStatuses.Draft or NotificationStatuses.Scheduled
            or NotificationStatuses.Paused))
            throw new InvalidOperationException(
                "Only draft, scheduled, or paused campaigns can be edited. Duplicate to create a new campaign.");

        ValidateContent(input);
        ValidateDeepLink(input.DeepLink);

        campaign.Title = input.Title.Trim();
        campaign.Message = input.Message.Trim();
        campaign.FullDescription = TrimOrNull(input.FullDescription, 8000);
        campaign.Category = string.IsNullOrWhiteSpace(input.Category) ? campaign.Category : input.Category.Trim();
        campaign.TemplateId = input.TemplateId;
        campaign.ImageUrl = TrimOrNull(input.ImageUrl, 1000);
        campaign.ThumbnailUrl = TrimOrNull(input.ThumbnailUrl, 1000);
        campaign.ActionLabel = TrimOrNull(input.ActionLabel, 60);
        campaign.DeepLink = TrimOrNull(input.DeepLink, 200);
        campaign.RelatedEntityType = TrimOrNull(input.RelatedEntityType, 60);
        campaign.RelatedEntityId = TrimOrNull(input.RelatedEntityId, 80);
        campaign.ScheduleType = NormalizeScheduleType(input.ScheduleType);
        campaign.StartDateTimeUtc = input.StartDateTimeUtc;
        campaign.EndDateTimeUtc = input.EndDateTimeUtc;
        campaign.Timezone = string.IsNullOrWhiteSpace(input.Timezone)
            ? campaign.Timezone
            : input.Timezone.Trim();
        campaign.RecurrenceConfigurationJson = input.Recurrence?.ToJson() ?? campaign.RecurrenceConfigurationJson;
        campaign.TargetAudienceConfigurationJson =
            (input.Audience ?? AudienceConfig.Parse(campaign.TargetAudienceConfigurationJson)).ToJson();
        campaign.UpdatedAtUtc = DateTime.UtcNow;

        await db.SaveChangesAsync(ct);
        return campaign;
    }

    public async Task<NotificationCampaign?> DuplicateAsync(int id, int adminId, CancellationToken ct)
    {
        var source = await db.NotificationCampaigns.AsNoTracking()
            .FirstOrDefaultAsync(c => c.Id == id, ct);
        if (source is null)
            return null;

        var copy = new NotificationCampaign
        {
            Title = Truncate($"{source.Title} (copy)", MaxTitleLength),
            Message = source.Message,
            FullDescription = source.FullDescription,
            Category = source.Category,
            TemplateId = source.TemplateId,
            ImageUrl = source.ImageUrl,
            ThumbnailUrl = source.ThumbnailUrl,
            ActionLabel = source.ActionLabel,
            DeepLink = source.DeepLink,
            RelatedEntityType = source.RelatedEntityType,
            RelatedEntityId = source.RelatedEntityId,
            Status = NotificationStatuses.Draft,
            ScheduleType = source.ScheduleType,
            StartDateTimeUtc = source.StartDateTimeUtc,
            EndDateTimeUtc = source.EndDateTimeUtc,
            Timezone = source.Timezone,
            RecurrenceConfigurationJson = source.RecurrenceConfigurationJson,
            TargetAudienceConfigurationJson = source.TargetAudienceConfigurationJson,
            CreatedByAdminId = adminId,
            CreatedAtUtc = DateTime.UtcNow,
            UpdatedAtUtc = DateTime.UtcNow,
        };

        db.NotificationCampaigns.Add(copy);
        await db.SaveChangesAsync(ct);
        return copy;
    }

    public async Task DeleteDraftAsync(int id, CancellationToken ct)
    {
        var campaign = await db.NotificationCampaigns.FirstOrDefaultAsync(c => c.Id == id, ct)
                       ?? throw new KeyNotFoundException("Notification not found.");

        if (campaign.Status != NotificationStatuses.Draft)
            throw new InvalidOperationException("Only draft notifications can be deleted.");

        db.NotificationCampaigns.Remove(campaign);
        await db.SaveChangesAsync(ct);
    }

    public async Task<NotificationCampaign> PublishNowAsync(int id, CancellationToken ct)
    {
        var campaign = await db.NotificationCampaigns.FirstOrDefaultAsync(c => c.Id == id, ct)
                       ?? throw new KeyNotFoundException("Notification not found.");

        if (campaign.Status is NotificationStatuses.Completed or NotificationStatuses.Cancelled)
            throw new InvalidOperationException("Cannot publish a completed or cancelled notification.");

        campaign.ScheduleType = NotificationScheduleTypes.Immediate;
        campaign.Status = NotificationStatuses.Publishing;
        campaign.PublishedAtUtc = DateTime.UtcNow;
        campaign.UpdatedAtUtc = DateTime.UtcNow;
        campaign.LastError = null;

        var key = $"{campaign.Id}:immediate:{DateTime.UtcNow:yyyyMMddHHmmss}";
        var execution = new NotificationScheduleExecution
        {
            CampaignId = campaign.Id,
            OccurrenceKey = key,
            ScheduledForUtc = DateTime.UtcNow,
            Status = NotificationExecutionStatuses.Pending,
        };
        db.NotificationScheduleExecutions.Add(execution);
        await db.SaveChangesAsync(ct);

        execution.Campaign = campaign;
        await dispatchService.ProcessExecutionAsync(execution, ct);

        await db.Entry(campaign).ReloadAsync(ct);
        return campaign;
    }

    public async Task<NotificationCampaign> ScheduleAsync(int id, CancellationToken ct)
    {
        var campaign = await db.NotificationCampaigns.FirstOrDefaultAsync(c => c.Id == id, ct)
                       ?? throw new KeyNotFoundException("Notification not found.");

        if (campaign.Status is NotificationStatuses.Completed or NotificationStatuses.Cancelled)
            throw new InvalidOperationException("Cannot schedule a completed or cancelled notification.");

        if (campaign.ScheduleType == NotificationScheduleTypes.Immediate)
            throw new InvalidOperationException("Use Publish Now for immediate delivery.");

        if (campaign.ScheduleType == NotificationScheduleTypes.OneTime &&
            campaign.StartDateTimeUtc is null)
            throw new InvalidOperationException("One-time schedules require a start date/time.");

        campaign.Status = NotificationStatuses.Scheduled;
        campaign.UpdatedAtUtc = DateTime.UtcNow;
        campaign.PublishedAtUtc ??= DateTime.UtcNow;
        await db.SaveChangesAsync(ct);

        await dispatchService.PlanUpcomingExecutionsAsync(ct);
        return campaign;
    }

    public async Task<NotificationCampaign> PauseAsync(int id, CancellationToken ct)
    {
        var campaign = await RequireAsync(id, ct);
        if (campaign.Status is not (NotificationStatuses.Scheduled or NotificationStatuses.Published
            or NotificationStatuses.Publishing))
            throw new InvalidOperationException("Only scheduled or published campaigns can be paused.");

        campaign.Status = NotificationStatuses.Paused;
        campaign.UpdatedAtUtc = DateTime.UtcNow;
        await db.SaveChangesAsync(ct);
        return campaign;
    }

    public async Task<NotificationCampaign> ResumeAsync(int id, CancellationToken ct)
    {
        var campaign = await RequireAsync(id, ct);
        if (campaign.Status != NotificationStatuses.Paused)
            throw new InvalidOperationException("Only paused campaigns can be resumed.");

        campaign.Status = campaign.ScheduleType == NotificationScheduleTypes.Immediate
            ? NotificationStatuses.Published
            : NotificationStatuses.Scheduled;
        campaign.UpdatedAtUtc = DateTime.UtcNow;
        await db.SaveChangesAsync(ct);
        await dispatchService.PlanUpcomingExecutionsAsync(ct);
        return campaign;
    }

    public async Task<NotificationCampaign> CancelAsync(int id, CancellationToken ct)
    {
        var campaign = await RequireAsync(id, ct);
        if (campaign.Status is NotificationStatuses.Completed or NotificationStatuses.Cancelled)
            throw new InvalidOperationException("Campaign is already closed.");

        campaign.Status = NotificationStatuses.Cancelled;
        campaign.CancelledAtUtc = DateTime.UtcNow;
        campaign.UpdatedAtUtc = DateTime.UtcNow;

        var pending = await db.NotificationScheduleExecutions
            .Where(e => e.CampaignId == id && e.Status == NotificationExecutionStatuses.Pending)
            .ToListAsync(ct);
        foreach (var execution in pending)
        {
            execution.Status = NotificationExecutionStatuses.Skipped;
            execution.FailureReason = "Campaign cancelled.";
            execution.CompletedAtUtc = DateTime.UtcNow;
        }

        await db.SaveChangesAsync(ct);
        return campaign;
    }

    public async Task<int> RetryFailedDeliveriesAsync(int campaignId, CancellationToken ct)
    {
        var campaign = await RequireAsync(campaignId, ct);
        if (campaign.Status is NotificationStatuses.Cancelled or NotificationStatuses.Paused)
            throw new InvalidOperationException("Cannot retry while paused or cancelled.");

        var now = DateTime.UtcNow;
        var cutoff = NotificationRetention.InboxCutoff(now);
        var failed = await db.NotificationDeliveries
            .Where(d => d.CampaignId == campaignId &&
                        d.DeliveryStatus == NotificationDeliveryStatuses.Failed && d.CreatedAtUtc > cutoff)
            .OrderByDescending(d => d.Id)
            .Take(200)
            .ToListAsync(ct);

        var retried = 0;
        foreach (var delivery in failed)
        {
            var device = await NotificationRetention.CurrentDevices(db, now)
                .FirstOrDefaultAsync(d => d.DeviceId == delivery.DeviceId, ct);
            if (device is null)
                continue;

            delivery.AttemptCount += 1;
            delivery.LastAttemptAtUtc = DateTime.UtcNow;

            var push = await fcmPushService.SendAsync(
                device.FcmToken,
                campaign.Title,
                campaign.Message,
                new Dictionary<string, string>
                {
                    ["campaignId"] = campaign.Id.ToString(),
                    ["deepLink"] = campaign.DeepLink ?? "official_updates",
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
                delivery.FailureReason = null;
                retried++;
            }
            else
            {
                delivery.DeliveryStatus = NotificationDeliveryStatuses.Failed;
                delivery.FailureReason = push.Error;
            }
        }

        await db.SaveChangesAsync(ct);
        return retried;
    }

    async Task<NotificationCampaign> RequireAsync(int id, CancellationToken ct) =>
        await db.NotificationCampaigns.FirstOrDefaultAsync(c => c.Id == id, ct)
        ?? throw new KeyNotFoundException("Notification not found.");

    static void ValidateContent(SaveCampaignInput input)
    {
        if (string.IsNullOrWhiteSpace(input.Title))
            throw new ArgumentException("Title is required.");
        if (input.Title.Trim().Length > MaxTitleLength)
            throw new ArgumentException($"Title must be at most {MaxTitleLength} characters.");
        if (string.IsNullOrWhiteSpace(input.Message))
            throw new ArgumentException("Message is required.");
        if (input.Message.Trim().Length > MaxMessageLength)
            throw new ArgumentException($"Message must be at most {MaxMessageLength} characters (push preview limit).");
    }

    static void ValidateDeepLink(string? deepLink)
    {
        if (!NotificationDeepLinks.IsAllowed(deepLink))
            throw new ArgumentException(
                "Deep link must use an allowlisted in-app route (no external http/https URLs).");
    }

    static string NormalizeScheduleType(string? scheduleType)
    {
        var value = string.IsNullOrWhiteSpace(scheduleType)
            ? NotificationScheduleTypes.Immediate
            : scheduleType.Trim();

        return value switch
        {
            NotificationScheduleTypes.Immediate => value,
            NotificationScheduleTypes.OneTime => value,
            NotificationScheduleTypes.Daily => value,
            NotificationScheduleTypes.Weekly => value,
            NotificationScheduleTypes.SelectedDates => value,
            NotificationScheduleTypes.DateRange => value,
            NotificationScheduleTypes.ControlledRandom => value,
            _ => throw new ArgumentException($"Unsupported schedule type: {value}"),
        };
    }

    static string? TrimOrNull(string? value, int max)
    {
        if (string.IsNullOrWhiteSpace(value))
            return null;
        var trimmed = value.Trim();
        return trimmed.Length <= max ? trimmed : trimmed[..max];
    }

    static string Truncate(string value, int max) =>
        value.Length <= max ? value : value[..max];
}

public sealed class SaveCampaignInput
{
    public string Title { get; set; } = "";
    public string Message { get; set; } = "";
    public string? FullDescription { get; set; }
    public string? Category { get; set; }
    public int? TemplateId { get; set; }
    public string? ImageUrl { get; set; }
    public string? ThumbnailUrl { get; set; }
    public string? ActionLabel { get; set; }
    public string? DeepLink { get; set; }
    public string? RelatedEntityType { get; set; }
    public string? RelatedEntityId { get; set; }
    public string? ScheduleType { get; set; }
    public DateTime? StartDateTimeUtc { get; set; }
    public DateTime? EndDateTimeUtc { get; set; }
    public string? Timezone { get; set; }
    public RecurrenceConfig? Recurrence { get; set; }
    public AudienceConfig? Audience { get; set; }
}
