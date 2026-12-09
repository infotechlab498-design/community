using Community.Api.Data;
using Community.Api.Models.Notifications;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Services.Notifications;

public static class NotificationRetention
{
    public const string EnableCleanupKey = "NotificationRetention:EnableDatabaseCleanup";

    public static DateTime InboxCutoff(DateTime utcNow) => utcNow.AddHours(-48);
    public static DateTime DeviceCutoff(DateTime utcNow) => utcNow.AddDays(-30);

    public static IQueryable<DeviceNotification> CurrentInbox(
        ApplicationDbContext db, string deviceId, DateTime utcNow)
    {
        var cutoff = InboxCutoff(utcNow);
        return db.DeviceNotifications.Where(n =>
            n.DeviceId == deviceId && n.CreatedAtUtc > cutoff);
    }

    public static IQueryable<DevicePushToken> CurrentDevices(
        ApplicationDbContext db, DateTime utcNow)
    {
        var cutoff = DeviceCutoff(utcNow);
        return db.DevicePushTokens.Where(d => d.IsActive && d.LastSeenAtUtc > cutoff);
    }
}

public sealed class NotificationRetentionService(ApplicationDbContext db)
{
    // Each delete is scoped by its timestamp and safe to repeat after a partial failure.
    public async Task<(int Inbox, int Deliveries, int Devices)> PurgeAsync(
        DateTime utcNow, CancellationToken ct)
    {
        var inboxCutoff = NotificationRetention.InboxCutoff(utcNow);
        var deviceCutoff = NotificationRetention.DeviceCutoff(utcNow);

        var inbox = await db.DeviceNotifications
            .Where(n => n.CreatedAtUtc <= inboxCutoff)
            .ExecuteDeleteAsync(ct);
        var deliveries = await db.NotificationDeliveries
            .Where(d => d.CreatedAtUtc <= inboxCutoff)
            .ExecuteDeleteAsync(ct);
        var devices = await db.DevicePushTokens
            .Where(d => d.LastSeenAtUtc <= deviceCutoff)
            .ExecuteDeleteAsync(ct);

        return (inbox, deliveries, devices);
    }
}

public sealed class NotificationRetentionWorker(
    IServiceScopeFactory scopes,
    IConfiguration configuration,
    TimeProvider clock,
    ILogger<NotificationRetentionWorker> logger) : BackgroundService
{
    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(TimeSpan.FromMinutes(15), clock);

        // Wait for startup/database initialization. Recheck the opt-in on every tick.
        while (await timer.WaitForNextTickAsync(stoppingToken))
        {
            if (!configuration.GetValue<bool>(NotificationRetention.EnableCleanupKey))
                continue;

            try
            {
                using var scope = scopes.CreateScope();
                var retention = scope.ServiceProvider.GetRequiredService<NotificationRetentionService>();
                var (inbox, deliveries, devices) = await retention.PurgeAsync(
                    clock.GetUtcNow().UtcDateTime, stoppingToken);
                if (inbox + deliveries + devices != 0)
                    logger.LogInformation(
                        "Notification cleanup removed {Inbox} inbox items, {Deliveries} delivery records and {Devices} registrations.",
                        inbox, deliveries, devices);
            }
            catch (OperationCanceledException) when (stoppingToken.IsCancellationRequested)
            {
                break;
            }
            catch (Exception ex)
            {
                logger.LogError(ex, "Notification cleanup failed; the worker will retry.");
            }
        }
    }
}
