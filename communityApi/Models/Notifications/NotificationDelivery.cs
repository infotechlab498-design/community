namespace Community.Api.Models.Notifications;

public class NotificationDelivery
{
    public long Id { get; set; }

    public int CampaignId { get; set; }

    public NotificationCampaign Campaign { get; set; } = null!;

    public long? ScheduleExecutionId { get; set; }

    public required string DeviceId { get; set; }

    public string Provider { get; set; } = "Fcm";

    public string? ProviderMessageId { get; set; }

    public required string DeliveryStatus { get; set; } =
        NotificationDeliveryStatuses.Queued;

    public int AttemptCount { get; set; }

    public DateTime? LastAttemptAtUtc { get; set; }

    public DateTime? DeliveredAtUtc { get; set; }

    public string? FailureReason { get; set; }

    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;
}
