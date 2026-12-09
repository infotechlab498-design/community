using Community.Api.Data;
using Community.Api.DTOs.Notifications;
using Community.Api.Services.Notifications;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Controllers;

[ApiController]
[Route("api/notifications")]
public sealed class NotificationsController(ApplicationDbContext db, TimeProvider clock) : ControllerBase
{
    const string DeviceHeader = "X-Device-Id";

    [HttpGet]
    public async Task<ActionResult<IEnumerable<DeviceInboxItemDto>>> List(
        [FromQuery] bool unreadOnly = false,
        CancellationToken ct = default)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var query = Inbox(deviceId).AsNoTracking();

        if (unreadOnly)
            query = query.Where(n => !n.IsRead);

        var items = await query
            .OrderByDescending(n => n.CreatedAtUtc)
            .Take(100)
            .ToListAsync(ct);

        return Ok(items.Select(DeviceInboxItemDto.From));
    }

    [HttpGet("unread-count")]
    public async Task<ActionResult<object>> UnreadCount(CancellationToken ct)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var count = await Inbox(deviceId).CountAsync(n => !n.IsRead, ct);

        return Ok(new { count });
    }

    [HttpGet("{id:long}")]
    public async Task<ActionResult<DeviceInboxItemDto>> Get(long id, CancellationToken ct)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var item = await Inbox(deviceId).AsNoTracking()
            .FirstOrDefaultAsync(n => n.Id == id, ct);

        if (item is null)
            return NotFound(new { message = "Notification not found." });

        return Ok(DeviceInboxItemDto.From(item));
    }

    [HttpPost("{id:long}/read")]
    public async Task<IActionResult> MarkRead(long id, CancellationToken ct)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var now = clock.GetUtcNow().UtcDateTime;
        var matching = NotificationRetention.CurrentInbox(db, deviceId, now)
            .Where(n => n.Id == id);
        var updated = await matching.Where(n => !n.IsRead)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(n => n.IsRead, true)
                .SetProperty(n => n.ReadAtUtc, (DateTime?)now), ct);

        if (updated == 0 && !await matching.AnyAsync(ct))
            return NotFound(new { message = "Notification not found." });

        return NoContent();
    }

    [HttpPost("read-all")]
    public async Task<ActionResult<object>> MarkAllRead(CancellationToken ct)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var now = clock.GetUtcNow().UtcDateTime;
        var marked = await NotificationRetention.CurrentInbox(db, deviceId, now)
            .Where(n => !n.IsRead)
            .ExecuteUpdateAsync(setters => setters
                .SetProperty(n => n.IsRead, true)
                .SetProperty(n => n.ReadAtUtc, (DateTime?)now), ct);
        return Ok(new { marked });
    }

    IQueryable<Community.Api.Models.Notifications.DeviceNotification> Inbox(string deviceId) =>
        NotificationRetention.CurrentInbox(db, deviceId, clock.GetUtcNow().UtcDateTime);

    bool TryGetDeviceId(out string deviceId)
    {
        deviceId = Request.Headers[DeviceHeader].FirstOrDefault()?.Trim() ?? "";
        return !string.IsNullOrWhiteSpace(deviceId) && deviceId.Length <= 80;
    }
}
