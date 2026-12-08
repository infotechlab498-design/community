using Community.Api.Data;
using Community.Api.DTOs.Notifications;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Controllers;

[ApiController]
[Route("api/notifications")]
public sealed class NotificationsController(ApplicationDbContext db) : ControllerBase
{
    const string DeviceHeader = "X-Device-Id";

    [HttpGet]
    public async Task<ActionResult<IEnumerable<DeviceInboxItemDto>>> List(
        [FromQuery] bool unreadOnly = false,
        CancellationToken ct = default)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var query = db.DeviceNotifications
            .AsNoTracking()
            .Where(n => n.DeviceId == deviceId);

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

        var count = await db.DeviceNotifications
            .CountAsync(n => n.DeviceId == deviceId && !n.IsRead, ct);

        return Ok(new { count });
    }

    [HttpGet("{id:long}")]
    public async Task<ActionResult<DeviceInboxItemDto>> Get(long id, CancellationToken ct)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var item = await db.DeviceNotifications
            .AsNoTracking()
            .FirstOrDefaultAsync(n => n.Id == id && n.DeviceId == deviceId, ct);

        if (item is null)
            return NotFound(new { message = "Notification not found." });

        return Ok(DeviceInboxItemDto.From(item));
    }

    [HttpPost("{id:long}/read")]
    public async Task<IActionResult> MarkRead(long id, CancellationToken ct)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var item = await db.DeviceNotifications
            .FirstOrDefaultAsync(n => n.Id == id && n.DeviceId == deviceId, ct);
        if (item is null)
            return NotFound(new { message = "Notification not found." });

        if (!item.IsRead)
        {
            item.IsRead = true;
            item.ReadAtUtc = DateTime.UtcNow;
            await db.SaveChangesAsync(ct);
        }

        return NoContent();
    }

    [HttpPost("read-all")]
    public async Task<ActionResult<object>> MarkAllRead(CancellationToken ct)
    {
        if (!TryGetDeviceId(out var deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var unread = await db.DeviceNotifications
            .Where(n => n.DeviceId == deviceId && !n.IsRead)
            .ToListAsync(ct);

        var now = DateTime.UtcNow;
        foreach (var item in unread)
        {
            item.IsRead = true;
            item.ReadAtUtc = now;
        }

        await db.SaveChangesAsync(ct);
        return Ok(new { marked = unread.Count });
    }

    bool TryGetDeviceId(out string deviceId)
    {
        deviceId = Request.Headers[DeviceHeader].FirstOrDefault()?.Trim() ?? "";
        return !string.IsNullOrWhiteSpace(deviceId) && deviceId.Length <= 80;
    }
}
