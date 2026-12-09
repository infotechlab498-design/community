using Community.Api.Data;
using Community.Api.Models.Notifications;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Services.Notifications;

public sealed class NotificationAudienceService(ApplicationDbContext db, TimeProvider clock)
{
    public async Task<int> EstimateCountAsync(AudienceConfig audience, CancellationToken ct)
    {
        var query = ActiveDevices();
        query = ApplyAudience(query, audience);
        return await query.Select(d => d.DeviceId).Distinct().CountAsync(ct);
    }

    public async Task<IReadOnlyList<DevicePushToken>> ResolveDevicesAsync(
        AudienceConfig audience,
        CancellationToken ct)
    {
        var query = ApplyAudience(ActiveDevices(), audience);
        var devices = await query.ToListAsync(ct);

        // Deduplicate by DeviceId (unique index already, but keep defensive).
        return devices
            .GroupBy(d => d.DeviceId, StringComparer.Ordinal)
            .Select(g => g.OrderByDescending(x => x.UpdatedAtUtc).First())
            .ToList();
    }

    IQueryable<DevicePushToken> ActiveDevices() =>
        NotificationRetention.CurrentDevices(db, clock.GetUtcNow().UtcDateTime).AsNoTracking();

    static IQueryable<DevicePushToken> ApplyAudience(
        IQueryable<DevicePushToken> query,
        AudienceConfig audience)
    {
        var mode = audience.Mode?.Trim() ?? "AllDevices";
        if (mode.Equals("Blocks", StringComparison.OrdinalIgnoreCase) ||
            mode.Equals("SelectedSectors", StringComparison.OrdinalIgnoreCase))
        {
            var blocks = audience.BlockIds
                .Where(b => !string.IsNullOrWhiteSpace(b))
                .Select(b => b.Trim().ToUpperInvariant())
                .Distinct()
                .ToList();

            if (blocks.Count == 0)
                return query.Where(_ => false);

            return query.Where(d =>
                d.PreferredBlockId != null &&
                blocks.Contains(d.PreferredBlockId.ToUpper()));
        }

        // AllDevices / AllRegistered / default
        return query;
    }
}
