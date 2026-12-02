using Community.Api.Data;
using Community.Api.DTOs.Notifications;
using Community.Api.Models.Notifications;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Controllers;

[ApiController]
[Route("api/devices")]
public sealed class DevicesController(ApplicationDbContext db) : ControllerBase
{
    [HttpPost("push-token")]
    public async Task<IActionResult> RegisterPushToken(
        [FromBody] RegisterPushTokenRequest request,
        CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(request.DeviceId) || request.DeviceId.Length > 80)
            return BadRequest(new { message = "DeviceId is required (max 80 chars)." });

        var deviceId = request.DeviceId.Trim();
        var platform = string.IsNullOrWhiteSpace(request.Platform)
            ? "android"
            : request.Platform.Trim().ToLowerInvariant();

        if (platform is not ("android" or "ios" or "web"))
            return BadRequest(new { message = "Platform must be android, ios, or web." });

        var existing = await db.DevicePushTokens
            .FirstOrDefaultAsync(d => d.DeviceId == deviceId, ct);

        var block = string.IsNullOrWhiteSpace(request.PreferredBlockId)
            ? null
            : request.PreferredBlockId.Trim().ToUpperInvariant();

        if (existing is null)
        {
            db.DevicePushTokens.Add(new DevicePushToken
            {
                DeviceId = deviceId,
                FcmToken = string.IsNullOrWhiteSpace(request.FcmToken) ? null : request.FcmToken.Trim(),
                Platform = platform,
                PreferredBlockId = block,
                IsActive = true,
                CreatedAtUtc = DateTime.UtcNow,
                UpdatedAtUtc = DateTime.UtcNow,
                LastSeenAtUtc = DateTime.UtcNow,
            });
        }
        else
        {
            if (!string.IsNullOrWhiteSpace(request.FcmToken))
                existing.FcmToken = request.FcmToken.Trim();
            existing.Platform = platform;
            if (block is not null)
                existing.PreferredBlockId = block;
            existing.IsActive = true;
            existing.UpdatedAtUtc = DateTime.UtcNow;
            existing.LastSeenAtUtc = DateTime.UtcNow;
        }

        await db.SaveChangesAsync(ct);
        return Ok(new { registered = true });
    }

    [HttpDelete("push-token")]
    public async Task<IActionResult> DeactivatePushToken(
        [FromHeader(Name = "X-Device-Id")] string? deviceId,
        CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(deviceId))
            return BadRequest(new { message = "X-Device-Id header is required." });

        var existing = await db.DevicePushTokens
            .FirstOrDefaultAsync(d => d.DeviceId == deviceId.Trim(), ct);
        if (existing is null)
            return NoContent();

        existing.IsActive = false;
        existing.FcmToken = null;
        existing.UpdatedAtUtc = DateTime.UtcNow;
        await db.SaveChangesAsync(ct);
        return NoContent();
    }
}
