namespace Community.Api.Models.Notifications;

public class NotificationCampaign
{
    public int Id { get; set; }

    public required string Title { get; set; }

    public required string Message { get; set; }

    public string? FullDescription { get; set; }

    public required string Category { get; set; }

    public int? TemplateId { get; set; }

    public NotificationTemplate? Template { get; set; }

    public string? ImageUrl { get; set; }

    public string? ThumbnailUrl { get; set; }

    public string? ActionLabel { get; set; }

    public string? DeepLink { get; set; }

    public string? RelatedEntityType { get; set; }

    public string? RelatedEntityId { get; set; }

    public required string Status { get; set; } = NotificationStatuses.Draft;

    public required string ScheduleType { get; set; } = NotificationScheduleTypes.Immediate;

    public DateTime? StartDateTimeUtc { get; set; }

    public DateTime? EndDateTimeUtc { get; set; }

    public string Timezone { get; set; } = "Asia/Karachi";

    /// <summary>JSON recurrence configuration (weekdays, selected dates, random bounds, etc.).</summary>
    public string? RecurrenceConfigurationJson { get; set; }

    /// <summary>JSON audience configuration (AllDevices / Blocks).</summary>
    public string? TargetAudienceConfigurationJson { get; set; }

    public int CreatedByAdminId { get; set; }

    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

    public DateTime UpdatedAtUtc { get; set; } = DateTime.UtcNow;

    public DateTime? PublishedAtUtc { get; set; }

    public DateTime? CancelledAtUtc { get; set; }

    public string? LastError { get; set; }

    public ICollection<NotificationScheduleExecution> Executions { get; set; } =
        new List<NotificationScheduleExecution>();

    public ICollection<DeviceNotification> DeviceNotifications { get; set; } =
        new List<DeviceNotification>();

    public ICollection<NotificationDelivery> Deliveries { get; set; } =
        new List<NotificationDelivery>();
}
