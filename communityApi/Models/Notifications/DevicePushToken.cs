namespace Community.Api.Models.Notifications;

public class DevicePushToken
{
    public long Id { get; set; }

    public required string DeviceId { get; set; }

    public string? FcmToken { get; set; }

    public required string Platform { get; set; }

    public string? PreferredBlockId { get; set; }

    public bool IsActive { get; set; } = true;

    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

    public DateTime UpdatedAtUtc { get; set; } = DateTime.UtcNow;

    public DateTime LastSeenAtUtc { get; set; } = DateTime.UtcNow;
}
