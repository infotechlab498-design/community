using Community.Api.Controllers;
using Community.Api.Data;
using Community.Api.DTOs.Notifications;
using Community.Api.Models.Notifications;
using Community.Api.Services.Notifications;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace Community.Api.Tests;

public sealed class NotificationRetentionTests
{
    private static readonly DateTime Now = new(2026, 12, 9, 5, 0, 0, DateTimeKind.Utc);

    [Fact]
    public async Task Inbox_expiry_applies_to_list_count_detail_and_read_before_cleanup()
    {
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync();
        await using var db = CreateDb(connection);
        await db.Database.EnsureCreatedAsync();
        var campaign = NewCampaign();
        db.Add(campaign);
        var recent = Notice(campaign, "this-install", Now.AddHours(-48).AddSeconds(1));
        var expired = Notice(campaign, "this-install", Now.AddHours(-48));
        var otherDevice = Notice(campaign, "other-install", Now);
        db.AddRange(recent, expired, otherDevice);
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();

        var controller = new NotificationsController(db, new FixedClock())
        {
            ControllerContext = new ControllerContext { HttpContext = new DefaultHttpContext() }
        };
        controller.Request.Headers["X-Device-Id"] = "this-install";

        var list = Assert.IsType<OkObjectResult>((await controller.List(true)).Result);
        Assert.Equal(recent.Id, Assert.Single(
            Assert.IsAssignableFrom<IEnumerable<DeviceInboxItemDto>>(list.Value)).Id);
        var unread = Assert.IsType<OkObjectResult>((await controller.UnreadCount(default)).Result);
        Assert.Equal(1, IntProperty(unread, "count"));
        Assert.IsType<NotFoundObjectResult>((await controller.Get(expired.Id, default)).Result);
        Assert.IsType<NotFoundObjectResult>((await controller.Get(otherDevice.Id, default)).Result);
        Assert.IsType<NotFoundObjectResult>(await controller.MarkRead(expired.Id, default));

        var markAll = Assert.IsType<OkObjectResult>((await controller.MarkAllRead(default)).Result);
        Assert.Equal(1, IntProperty(markAll, "marked"));
        Assert.IsType<NoContentResult>(await controller.MarkRead(recent.Id, default));
        var saved = await db.DeviceNotifications.OrderBy(n => n.Id).ToListAsync();
        Assert.True(saved.Single(n => n.Id == recent.Id).IsRead);
        Assert.False(saved.Single(n => n.Id == expired.Id).IsRead);
        Assert.False(saved.Single(n => n.Id == otherDevice.Id).IsRead);
    }

    [Fact]
    public async Task Cleanup_removes_only_expired_rows_and_preserves_campaigns_and_active_devices()
    {
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync();
        await using var db = CreateDb(connection);
        await db.Database.EnsureCreatedAsync();
        var campaign = NewCampaign();
        db.Add(campaign);
        var expired = Now.AddHours(-48);
        db.AddRange(
            Notice(campaign, "inactive", expired),
            Notice(campaign, "active", expired.AddSeconds(1)),
            new NotificationDelivery { DeliveryStatus = NotificationDeliveryStatuses.Queued, Campaign = campaign, DeviceId = "inactive", CreatedAtUtc = expired },
            new NotificationDelivery { DeliveryStatus = NotificationDeliveryStatuses.Queued, Campaign = campaign, DeviceId = "active", CreatedAtUtc = Now },
            new DevicePushToken { Platform = "android", DeviceId = "inactive", LastSeenAtUtc = Now.AddDays(-30), IsActive = true },
            new DevicePushToken { Platform = "android", DeviceId = "active", LastSeenAtUtc = Now.AddDays(-30).AddSeconds(1), IsActive = true },
            new DevicePushToken { Platform = "android", DeviceId = "disabled", LastSeenAtUtc = Now, IsActive = false });
        await db.SaveChangesAsync();
        db.ChangeTracker.Clear();

        var current = await NotificationRetention.CurrentDevices(db, Now).Select(d => d.DeviceId).ToListAsync();
        Assert.Equal("active", Assert.Single(current));

        var service = new NotificationRetentionService(db);
        Assert.Equal((1, 1, 1), await service.PurgeAsync(Now, default));
        Assert.Equal((0, 0, 0), await service.PurgeAsync(Now, default));
        Assert.Equal("active", (await db.DeviceNotifications.SingleAsync()).DeviceId);
        Assert.Equal("active", (await db.NotificationDeliveries.SingleAsync()).DeviceId);
        Assert.Equal(2, await db.DevicePushTokens.CountAsync());
        Assert.False(await db.DevicePushTokens.AnyAsync(d => d.DeviceId == "inactive"));
        Assert.Equal(campaign.Id, (await db.NotificationCampaigns.SingleAsync()).Id);
    }

    private static ApplicationDbContext CreateDb(SqliteConnection connection)
    {
        var options = new DbContextOptionsBuilder<ApplicationDbContext>();
        var password = Environment.GetEnvironmentVariable("NH_SQL_RETENTION_TEST_PASSWORD");
        if (string.IsNullOrEmpty(password))
            return new ApplicationDbContext(options.UseSqlite(connection).Options);

        // Deliberately accept only a password, never a server/connection string.
        // The target is always the disposable loopback container with a new database.
        var sql = new Microsoft.Data.SqlClient.SqlConnectionStringBuilder
        {
            DataSource = "127.0.0.1,14330",
            InitialCatalog = "NeighborHubRetentionTest_" + Guid.NewGuid().ToString("N"),
            UserID = "sa",
            Password = password,
            Encrypt = true,
            TrustServerCertificate = true,
            ConnectTimeout = 10
        };
        return new ApplicationDbContext(options.UseSqlServer(sql.ConnectionString).Options);
    }

    private static NotificationCampaign NewCampaign() => new()
    {
        Title = "Sample campaign",
        Message = "Synthetic test data",
        Category = "General",
        Status = NotificationStatuses.Completed,
        ScheduleType = NotificationScheduleTypes.Immediate
    };

    private static DeviceNotification Notice(NotificationCampaign campaign, string deviceId, DateTime createdAt) =>
        new() { Campaign = campaign, DeviceId = deviceId, CreatedAtUtc = createdAt,
            Title = campaign.Title, Message = campaign.Message, Category = campaign.Category };

    private static int IntProperty(OkObjectResult result, string name) =>
        Assert.IsType<int>(result.Value!.GetType().GetProperty(name)!.GetValue(result.Value));

    private sealed class FixedClock : TimeProvider
    {
        public override DateTimeOffset GetUtcNow() => new(Now);
    }
}
