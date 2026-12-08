namespace Community.Api.Models.Notifications;

public static class NotificationStatuses
{
    public const string Draft = "Draft";
    public const string Scheduled = "Scheduled";
    public const string Publishing = "Publishing";
    public const string Published = "Published";
    public const string Paused = "Paused";
    public const string Completed = "Completed";
    public const string Cancelled = "Cancelled";
    public const string Failed = "Failed";
}

public static class NotificationScheduleTypes
{
    public const string Immediate = "Immediate";
    public const string OneTime = "OneTime";
    public const string Daily = "Daily";
    public const string Weekly = "Weekly";
    public const string SelectedDates = "SelectedDates";
    public const string DateRange = "DateRange";
    public const string ControlledRandom = "ControlledRandom";
}

public static class NotificationDeliveryStatuses
{
    public const string Queued = "Queued";
    public const string SentToProvider = "SentToProvider";
    public const string Failed = "Failed";
    public const string SkippedNoProvider = "SkippedNoProvider";
    public const string Read = "Read";
}

public static class NotificationExecutionStatuses
{
    public const string Pending = "Pending";
    public const string Processing = "Processing";
    public const string Completed = "Completed";
    public const string Failed = "Failed";
    public const string Skipped = "Skipped";
}

public static class NotificationDeepLinks
{
    public static readonly HashSet<string> AllowedPrefixes = new(StringComparer.OrdinalIgnoreCase)
    {
        "home",
        "water_supply",
        "water_timing",
        "shuttle",
        "contacts",
        "hospitals",
        "gym",
        "prayer",
        "official_updates",
        "notifications",
    };

    public static bool IsAllowed(string? deepLink)
    {
        if (string.IsNullOrWhiteSpace(deepLink))
            return true;

        var value = deepLink.Trim();
        if (value.StartsWith("http://", StringComparison.OrdinalIgnoreCase) ||
            value.StartsWith("https://", StringComparison.OrdinalIgnoreCase))
            return false;

        var prefix = value.Split([':', '/', '?'], 2, StringSplitOptions.RemoveEmptyEntries)[0];
        return AllowedPrefixes.Contains(prefix);
    }
}
