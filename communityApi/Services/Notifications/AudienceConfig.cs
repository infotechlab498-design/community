using System.Text.Json;
using System.Text.Json.Serialization;

namespace Community.Api.Services.Notifications;

public sealed class AudienceConfig
{
    public string Mode { get; set; } = "AllDevices";

    public List<string> BlockIds { get; set; } = [];

    public static AudienceConfig Parse(string? json)
    {
        if (string.IsNullOrWhiteSpace(json))
            return new AudienceConfig();

        try
        {
            return JsonSerializer.Deserialize<AudienceConfig>(json, JsonOptions)
                   ?? new AudienceConfig();
        }
        catch
        {
            return new AudienceConfig();
        }
    }

    public string ToJson() => JsonSerializer.Serialize(this, JsonOptions);

    static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    };
}

public sealed class RecurrenceConfig
{
    public string? TimeOfDay { get; set; } // HH:mm local

    public List<int> Weekdays { get; set; } = []; // 0=Sun .. 6=Sat

    public List<string> SelectedDates { get; set; } = []; // yyyy-MM-dd

    public int? MaxDeliveries { get; set; }

    public int? DeliveriesPerWeek { get; set; }

    public int? DeliveriesPerMonth { get; set; }

    public int? MinIntervalDays { get; set; }

    public int? MaxPerDay { get; set; } = 1;

    public static RecurrenceConfig Parse(string? json)
    {
        if (string.IsNullOrWhiteSpace(json))
            return new RecurrenceConfig();

        try
        {
            return JsonSerializer.Deserialize<RecurrenceConfig>(json, JsonOptions)
                   ?? new RecurrenceConfig();
        }
        catch
        {
            return new RecurrenceConfig();
        }
    }

    public string ToJson() => JsonSerializer.Serialize(this, JsonOptions);

    static readonly JsonSerializerOptions JsonOptions = new()
    {
        PropertyNamingPolicy = JsonNamingPolicy.CamelCase,
        DefaultIgnoreCondition = JsonIgnoreCondition.WhenWritingNull,
    };
}
