using Community.Api.Models.Notifications;
using Community.Api.Services.Notifications;

namespace Community.Api.DTOs.Notifications;

public sealed class NotificationTemplateDto
{
    public int Id { get; set; }
    public string TemplateKey { get; set; } = "";
    public string TemplateName { get; set; } = "";
    public string Category { get; set; } = "";
    public string DefaultTitle { get; set; } = "";
    public string DefaultMessage { get; set; } = "";
    public string? DefaultFullDescription { get; set; }
    public string? DefaultActionLabel { get; set; }
    public string? DefaultDeepLink { get; set; }

    public static NotificationTemplateDto From(NotificationTemplate t) => new()
    {
        Id = t.Id,
        TemplateKey = t.TemplateKey,
        TemplateName = t.TemplateName,
        Category = t.Category,
        DefaultTitle = t.DefaultTitle,
        DefaultMessage = t.DefaultMessage,
        DefaultFullDescription = t.DefaultFullDescription,
        DefaultActionLabel = t.DefaultActionLabel,
        DefaultDeepLink = t.DefaultDeepLink,
    };
}

public sealed class NotificationOverviewDto
{
    public int Total { get; set; }
    public int Draft { get; set; }
    public int Scheduled { get; set; }
    public int Published { get; set; }
    public int Paused { get; set; }
    public int FailedDeliveries { get; set; }
}

public sealed class NotificationCampaignDto
{
    public int Id { get; set; }
    public string Title { get; set; } = "";
    public string Message { get; set; } = "";
    public string? FullDescription { get; set; }
    public string Category { get; set; } = "";
    public int? TemplateId { get; set; }
    public string? TemplateName { get; set; }
    public string? ImageUrl { get; set; }
    public string? ThumbnailUrl { get; set; }
    public string? ActionLabel { get; set; }
    public string? DeepLink { get; set; }
    public string? RelatedEntityType { get; set; }
    public string? RelatedEntityId { get; set; }
    public string Status { get; set; } = "";
    public string ScheduleType { get; set; } = "";
    public DateTime? StartDateTimeUtc { get; set; }
    public DateTime? EndDateTimeUtc { get; set; }
    public string Timezone { get; set; } = "Asia/Karachi";
    public RecurrenceConfig? Recurrence { get; set; }
    public AudienceConfig? Audience { get; set; }
    public int CreatedByAdminId { get; set; }
    public DateTime CreatedAtUtc { get; set; }
    public DateTime UpdatedAtUtc { get; set; }
    public DateTime? PublishedAtUtc { get; set; }
    public string? LastError { get; set; }
    public int IntendedRecipients { get; set; }
    public int DeliveryQueued { get; set; }
    public int DeliverySentToProvider { get; set; }
    public int DeliveryFailed { get; set; }
    public int DeliverySkippedNoProvider { get; set; }
    public int ReadCount { get; set; }
    public int UnreadCount { get; set; }

    public static NotificationCampaignDto From(
        NotificationCampaign c,
        string? templateName = null,
        DeliveryStats? stats = null) => new()
    {
        Id = c.Id,
        Title = c.Title,
        Message = c.Message,
        FullDescription = c.FullDescription,
        Category = c.Category,
        TemplateId = c.TemplateId,
        TemplateName = templateName ?? c.Template?.TemplateName,
        ImageUrl = c.ImageUrl,
        ThumbnailUrl = c.ThumbnailUrl,
        ActionLabel = c.ActionLabel,
        DeepLink = c.DeepLink,
        RelatedEntityType = c.RelatedEntityType,
        RelatedEntityId = c.RelatedEntityId,
        Status = c.Status,
        ScheduleType = c.ScheduleType,
        StartDateTimeUtc = c.StartDateTimeUtc,
        EndDateTimeUtc = c.EndDateTimeUtc,
        Timezone = c.Timezone,
        Recurrence = RecurrenceConfig.Parse(c.RecurrenceConfigurationJson),
        Audience = AudienceConfig.Parse(c.TargetAudienceConfigurationJson),
        CreatedByAdminId = c.CreatedByAdminId,
        CreatedAtUtc = c.CreatedAtUtc,
        UpdatedAtUtc = c.UpdatedAtUtc,
        PublishedAtUtc = c.PublishedAtUtc,
        LastError = c.LastError,
        IntendedRecipients = stats?.Intended ?? 0,
        DeliveryQueued = stats?.Queued ?? 0,
        DeliverySentToProvider = stats?.Sent ?? 0,
        DeliveryFailed = stats?.Failed ?? 0,
        DeliverySkippedNoProvider = stats?.Skipped ?? 0,
        ReadCount = stats?.Read ?? 0,
        UnreadCount = stats?.Unread ?? 0,
    };
}

public sealed class DeliveryStats
{
    public int Intended { get; set; }
    public int Queued { get; set; }
    public int Sent { get; set; }
    public int Failed { get; set; }
    public int Skipped { get; set; }
    public int Read { get; set; }
    public int Unread { get; set; }
}

public sealed class SaveNotificationRequest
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

    public SaveCampaignInput ToInput() => new()
    {
        Title = Title,
        Message = Message,
        FullDescription = FullDescription,
        Category = Category,
        TemplateId = TemplateId,
        ImageUrl = ImageUrl,
        ThumbnailUrl = ThumbnailUrl,
        ActionLabel = ActionLabel,
        DeepLink = DeepLink,
        RelatedEntityType = RelatedEntityType,
        RelatedEntityId = RelatedEntityId,
        ScheduleType = ScheduleType,
        StartDateTimeUtc = StartDateTimeUtc,
        EndDateTimeUtc = EndDateTimeUtc,
        Timezone = Timezone,
        Recurrence = Recurrence,
        Audience = Audience,
    };
}

public sealed class AudienceCountRequest
{
    public AudienceConfig? Audience { get; set; }
}

public sealed class AudienceCountResponse
{
    public int EstimatedRecipients { get; set; }
    public bool PushProviderConfigured { get; set; }
}

public sealed class NotificationDeliveryDto
{
    public long Id { get; set; }
    public string DeviceId { get; set; } = "";
    public string DeliveryStatus { get; set; } = "";
    public int AttemptCount { get; set; }
    public DateTime? LastAttemptAtUtc { get; set; }
    public DateTime? DeliveredAtUtc { get; set; }
    public string? FailureReason { get; set; }
    public string? ProviderMessageId { get; set; }

    public static NotificationDeliveryDto From(NotificationDelivery d) => new()
    {
        Id = d.Id,
        DeviceId = MaskDevice(d.DeviceId),
        DeliveryStatus = d.DeliveryStatus,
        AttemptCount = d.AttemptCount,
        LastAttemptAtUtc = d.LastAttemptAtUtc,
        DeliveredAtUtc = d.DeliveredAtUtc,
        FailureReason = d.FailureReason,
        ProviderMessageId = d.ProviderMessageId,
    };

    static string MaskDevice(string deviceId)
    {
        if (string.IsNullOrEmpty(deviceId) || deviceId.Length <= 8)
            return "device****";
        return deviceId[..4] + "…" + deviceId[^4..];
    }
}

public sealed class DeviceInboxItemDto
{
    public long Id { get; set; }
    public int CampaignId { get; set; }
    public string Title { get; set; } = "";
    public string Message { get; set; } = "";
    public string? FullDescription { get; set; }
    public string Category { get; set; } = "";
    public string? ImageUrl { get; set; }
    public string? DeepLink { get; set; }
    public string? ActionLabel { get; set; }
    public bool IsRead { get; set; }
    public DateTime CreatedAtUtc { get; set; }
    public DateTime? ReadAtUtc { get; set; }

    public static DeviceInboxItemDto From(DeviceNotification n) => new()
    {
        Id = n.Id,
        CampaignId = n.CampaignId,
        Title = n.Title,
        Message = n.Message,
        FullDescription = n.FullDescription,
        Category = n.Category,
        ImageUrl = n.ImageUrl,
        DeepLink = n.DeepLink,
        ActionLabel = n.ActionLabel,
        IsRead = n.IsRead,
        CreatedAtUtc = n.CreatedAtUtc,
        ReadAtUtc = n.ReadAtUtc,
    };
}

public sealed class RegisterPushTokenRequest
{
    public string DeviceId { get; set; } = "";
    public string? FcmToken { get; set; }
    public string Platform { get; set; } = "android";
    public string? PreferredBlockId { get; set; }
}
