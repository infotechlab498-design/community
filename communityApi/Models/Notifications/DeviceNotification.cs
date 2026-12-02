namespace Community.Api.Models.Notifications;

public class DeviceNotification
{
    public long Id { get; set; }

    public required string DeviceId { get; set; }

    public int CampaignId { get; set; }

    public NotificationCampaign Campaign { get; set; } = null!;

    public long? ScheduleExecutionId { get; set; }

    public required string Title { get; set; }

    public required string Message { get; set; }

    public string? FullDescription { get; set; }

    public required string Category { get; set; }

    public string? ImageUrl { get; set; }

    public string? DeepLink { get; set; }

    public string? ActionLabel { get; set; }

    public bool IsRead { get; set; }

    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

    public DateTime? ReadAtUtc { get; set; }
}
