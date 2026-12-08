using Community.Api.Models.Notifications;

namespace Community.Api.Services.Notifications;

public sealed class NotificationScheduleCalculator
{
    public const string DefaultTimezone = "Asia/Karachi";

    public TimeZoneInfo ResolveTz(string? timezoneId)
    {
        var id = string.IsNullOrWhiteSpace(timezoneId) ? DefaultTimezone : timezoneId.Trim();
        foreach (var candidate in TimezoneCandidates(id))
        {
            try
            {
                return TimeZoneInfo.FindSystemTimeZoneById(candidate);
            }
            catch (TimeZoneNotFoundException)
            {
            }
            catch (InvalidTimeZoneException)
            {
            }
        }

        return TimeZoneInfo.Utc;
    }

    static IEnumerable<string> TimezoneCandidates(string id)
    {
        yield return id;
        if (id.Equals("Asia/Karachi", StringComparison.OrdinalIgnoreCase) ||
            id.Equals("PKT", StringComparison.OrdinalIgnoreCase) ||
            id.Contains("Pakistan", StringComparison.OrdinalIgnoreCase))
        {
            yield return "Pakistan Standard Time";
            yield return "Asia/Karachi";
        }
    }

    public DateTime ToUtc(DateTime localUnspecified, TimeZoneInfo tz) =>
        TimeZoneInfo.ConvertTimeToUtc(
            DateTime.SpecifyKind(localUnspecified, DateTimeKind.Unspecified),
            tz);

    public DateTime ToLocal(DateTime utc, TimeZoneInfo tz) =>
        TimeZoneInfo.ConvertTimeFromUtc(
            DateTime.SpecifyKind(utc, DateTimeKind.Utc),
            tz);

    /// <summary>
    /// Builds upcoming occurrence keys for a campaign within a planning window.
    /// </summary>
    public IReadOnlyList<(string OccurrenceKey, DateTime ScheduledForUtc)> PlanOccurrences(
        NotificationCampaign campaign,
        DateTime utcNow,
        DateTime planUntilUtc,
        IReadOnlyCollection<string> existingOccurrenceKeys)
    {
        var existing = new HashSet<string>(existingOccurrenceKeys, StringComparer.Ordinal);
        var tz = ResolveTz(campaign.Timezone);
        var recurrence = RecurrenceConfig.Parse(campaign.RecurrenceConfigurationJson);
        var results = new List<(string, DateTime)>();

        switch (campaign.ScheduleType)
        {
            case NotificationScheduleTypes.Immediate:
            {
                var key = $"{campaign.Id}:immediate";
                if (!existing.Contains(key))
                    results.Add((key, utcNow));
                break;
            }
            case NotificationScheduleTypes.OneTime:
            {
                if (campaign.StartDateTimeUtc is null)
                    break;
                var when = DateTime.SpecifyKind(campaign.StartDateTimeUtc.Value, DateTimeKind.Utc);
                var key = $"{campaign.Id}:once:{when:yyyyMMddHHmm}";
                if (!existing.Contains(key) && when <= planUntilUtc)
                    results.Add((key, when));
                break;
            }
            case NotificationScheduleTypes.Daily:
                AddDaily(campaign, recurrence, tz, utcNow, planUntilUtc, existing, results);
                break;
            case NotificationScheduleTypes.Weekly:
                AddWeekly(campaign, recurrence, tz, utcNow, planUntilUtc, existing, results);
                break;
            case NotificationScheduleTypes.SelectedDates:
                AddSelectedDates(campaign, recurrence, tz, utcNow, planUntilUtc, existing, results);
                break;
            case NotificationScheduleTypes.DateRange:
                AddDateRange(campaign, recurrence, tz, utcNow, planUntilUtc, existing, results);
                break;
            case NotificationScheduleTypes.ControlledRandom:
                AddControlledRandom(campaign, recurrence, tz, utcNow, planUntilUtc, existing, results);
                break;
        }

        if (campaign.EndDateTimeUtc is DateTime end)
        {
            var endUtc = DateTime.SpecifyKind(end, DateTimeKind.Utc);
            results = results.Where(r => r.Item2 <= endUtc).ToList();
        }

        if (recurrence.MaxDeliveries is int max && max > 0)
        {
            var already = existing.Count;
            var remaining = Math.Max(0, max - already);
            results = results.OrderBy(r => r.Item2).Take(remaining).ToList();
        }

        return results;
    }

    void AddDaily(
        NotificationCampaign campaign,
        RecurrenceConfig recurrence,
        TimeZoneInfo tz,
        DateTime utcNow,
        DateTime planUntilUtc,
        HashSet<string> existing,
        List<(string, DateTime)> results)
    {
        var (hour, minute) = ParseTime(recurrence.TimeOfDay);
        var localNow = ToLocal(utcNow, tz);
        var cursor = localNow.Date;
        var endLocal = ToLocal(planUntilUtc, tz).Date;

        while (cursor <= endLocal)
        {
            var local = new DateTime(cursor.Year, cursor.Month, cursor.Day, hour, minute, 0);
            var utc = ToUtc(local, tz);
            if (utc >= utcNow.AddSeconds(-30) && utc <= planUntilUtc)
            {
                var key = $"{campaign.Id}:daily:{utc:yyyyMMddHHmm}";
                if (!existing.Contains(key))
                    results.Add((key, utc));
            }
            cursor = cursor.AddDays(1);
        }
    }

    void AddWeekly(
        NotificationCampaign campaign,
        RecurrenceConfig recurrence,
        TimeZoneInfo tz,
        DateTime utcNow,
        DateTime planUntilUtc,
        HashSet<string> existing,
        List<(string, DateTime)> results)
    {
        var weekdays = recurrence.Weekdays.Count == 0
            ? [1, 2, 3, 4, 5]
            : recurrence.Weekdays.Distinct().ToList();
        var (hour, minute) = ParseTime(recurrence.TimeOfDay);
        var localNow = ToLocal(utcNow, tz);
        var cursor = localNow.Date;
        var endLocal = ToLocal(planUntilUtc, tz).Date;

        while (cursor <= endLocal)
        {
            if (weekdays.Contains((int)cursor.DayOfWeek))
            {
                var local = new DateTime(cursor.Year, cursor.Month, cursor.Day, hour, minute, 0);
                var utc = ToUtc(local, tz);
                if (utc >= utcNow.AddSeconds(-30) && utc <= planUntilUtc)
                {
                    var key = $"{campaign.Id}:weekly:{utc:yyyyMMddHHmm}";
                    if (!existing.Contains(key))
                        results.Add((key, utc));
                }
            }
            cursor = cursor.AddDays(1);
        }
    }

    void AddSelectedDates(
        NotificationCampaign campaign,
        RecurrenceConfig recurrence,
        TimeZoneInfo tz,
        DateTime utcNow,
        DateTime planUntilUtc,
        HashSet<string> existing,
        List<(string, DateTime)> results)
    {
        var (hour, minute) = ParseTime(recurrence.TimeOfDay);
        foreach (var dateText in recurrence.SelectedDates)
        {
            if (!DateOnly.TryParse(dateText, out var date))
                continue;
            var local = new DateTime(date.Year, date.Month, date.Day, hour, minute, 0);
            var utc = ToUtc(local, tz);
            if (utc < utcNow.AddSeconds(-30) || utc > planUntilUtc)
                continue;
            var key = $"{campaign.Id}:date:{utc:yyyyMMddHHmm}";
            if (!existing.Contains(key))
                results.Add((key, utc));
        }
    }

    void AddDateRange(
        NotificationCampaign campaign,
        RecurrenceConfig recurrence,
        TimeZoneInfo tz,
        DateTime utcNow,
        DateTime planUntilUtc,
        HashSet<string> existing,
        List<(string, DateTime)> results)
    {
        // Same as weekly within start/end bounds on campaign.
        AddWeekly(campaign, recurrence, tz, utcNow, planUntilUtc, existing, results);
    }

    void AddControlledRandom(
        NotificationCampaign campaign,
        RecurrenceConfig recurrence,
        TimeZoneInfo tz,
        DateTime utcNow,
        DateTime planUntilUtc,
        HashSet<string> existing,
        List<(string, DateTime)> results)
    {
        var weekdays = recurrence.Weekdays.Count == 0
            ? [0, 1, 2, 3, 4, 5, 6]
            : recurrence.Weekdays.Distinct().ToList();
        var (hour, minute) = ParseTime(recurrence.TimeOfDay);
        var perWeek = Math.Clamp(recurrence.DeliveriesPerWeek ?? 1, 1, 7);
        var minInterval = Math.Max(0, recurrence.MinIntervalDays ?? 1);
        var maxTotal = recurrence.MaxDeliveries ?? 12;

        var seed = campaign.Id * 397 ^ (campaign.StartDateTimeUtc?.Day ?? 1);
        var rng = new Random(seed);

        var localNow = ToLocal(utcNow, tz);
        var startLocal = campaign.StartDateTimeUtc is null
            ? localNow.Date
            : ToLocal(DateTime.SpecifyKind(campaign.StartDateTimeUtc.Value, DateTimeKind.Utc), tz).Date;
        var endLocal = campaign.EndDateTimeUtc is null
            ? ToLocal(planUntilUtc, tz).Date
            : ToLocal(DateTime.SpecifyKind(campaign.EndDateTimeUtc.Value, DateTimeKind.Utc), tz).Date;

        if (endLocal < startLocal)
            return;

        var candidates = new List<DateTime>();
        for (var d = startLocal; d <= endLocal; d = d.AddDays(1))
        {
            if (!weekdays.Contains((int)d.DayOfWeek))
                continue;
            candidates.Add(new DateTime(d.Year, d.Month, d.Day, hour, minute, 0));
        }

        var picked = new List<DateTime>();
        // Deterministic weekly buckets
        foreach (var weekGroup in candidates.GroupBy(c =>
                     System.Globalization.ISOWeek.GetYear(c) * 100 +
                     System.Globalization.ISOWeek.GetWeekOfYear(c)))
        {
            var pool = weekGroup.OrderBy(_ => rng.Next()).ToList();
            picked.AddRange(pool.Take(perWeek));
        }

        picked = picked.OrderBy(p => p).ToList();
        var filtered = new List<DateTime>();
        DateTime? last = null;
        foreach (var p in picked)
        {
            if (last is not null && (p.Date - last.Value.Date).TotalDays < minInterval)
                continue;
            filtered.Add(p);
            last = p;
            if (filtered.Count >= maxTotal)
                break;
        }

        foreach (var local in filtered)
        {
            var utc = ToUtc(local, tz);
            if (utc < utcNow.AddSeconds(-30) || utc > planUntilUtc)
                continue;
            var key = $"{campaign.Id}:rand:{utc:yyyyMMddHHmm}";
            if (!existing.Contains(key))
                results.Add((key, utc));
        }
    }

    static (int Hour, int Minute) ParseTime(string? timeOfDay)
    {
        if (string.IsNullOrWhiteSpace(timeOfDay))
            return (9, 0);
        var parts = timeOfDay.Split(':');
        if (parts.Length >= 2 &&
            int.TryParse(parts[0], out var h) &&
            int.TryParse(parts[1], out var m))
            return (Math.Clamp(h, 0, 23), Math.Clamp(m, 0, 59));
        return (9, 0);
    }
}
