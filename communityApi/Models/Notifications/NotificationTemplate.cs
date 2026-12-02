namespace Community.Api.Models.Notifications;

public class NotificationTemplate
{
    public int Id { get; set; }

    public required string TemplateKey { get; set; }

    public required string TemplateName { get; set; }

    public required string Category { get; set; }

    public required string DefaultTitle { get; set; }

    public required string DefaultMessage { get; set; }

    public string? DefaultFullDescription { get; set; }

    public string? DefaultActionLabel { get; set; }

    public string? DefaultDeepLink { get; set; }

    public bool IsActive { get; set; } = true;

    public int SortOrder { get; set; }

    public DateTime CreatedAtUtc { get; set; } = DateTime.UtcNow;

    public DateTime UpdatedAtUtc { get; set; } = DateTime.UtcNow;
}
