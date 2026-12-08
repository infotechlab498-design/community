namespace Community.Api.Models.Notifications;

public class NotificationScheduleExecution
{
    public long Id { get; set; }

    public int CampaignId { get; set; }

    public NotificationCampaign Campaign { get; set; } = null!;

    /// <summary>Stable key for this occurrence (e.g. campaignId:2026-04-01T07:00Z).</summary>
    public required string OccurrenceKey { get; set; }

    public DateTime ScheduledForUtc { get; set; }

    public required string Status { get; set; } = NotificationExecutionStatuses.Pending;

    public DateTime? StartedAtUtc { get; set; }

    public DateTime? CompletedAtUtc { get; set; }

    public string? FailureReason { get; set; }

    public int AttemptCount { get; set; }
}
