using Community.Api.Models.Notifications;
using Community.Api.Services.Notifications;
using Xunit;

namespace Community.Api.Tests;

public class NotificationScheduleCalculatorTests
{
    [Fact]
    public void OneTime_plans_single_occurrence()
    {
        var calc = new NotificationScheduleCalculator();
        var when = DateTime.UtcNow.AddHours(3);
        var campaign = new NotificationCampaign
        {
            Id = 42,
            Title = "Test",
            Message = "Hello",
            Category = "General",
            Status = NotificationStatuses.Scheduled,
            ScheduleType = NotificationScheduleTypes.OneTime,
            StartDateTimeUtc = when,
            Timezone = "Asia/Karachi",
        };

        var planned = calc.PlanOccurrences(
            campaign,
            DateTime.UtcNow,
            DateTime.UtcNow.AddDays(2),
            []);

        Assert.Single(planned);
        Assert.Equal(when, planned[0].ScheduledForUtc, TimeSpan.FromSeconds(1));
    }

    [Fact]
    public void DeepLink_rejects_external_urls()
    {
        Assert.False(NotificationDeepLinks.IsAllowed("https://evil.example"));
        Assert.True(NotificationDeepLinks.IsAllowed("water_supply"));
        Assert.True(NotificationDeepLinks.IsAllowed(null));
    }
}
