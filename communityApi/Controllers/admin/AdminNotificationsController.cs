using System.Security.Claims;
using Community.Api.Data;
using Community.Api.DTOs.Notifications;
using Community.Api.Models.Notifications;
using Community.Api.Services.Notifications;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Controllers.Admin;

[ApiController]
[Route("api/admin/notifications")]
[Authorize(Roles = "Admin")]
public sealed class AdminNotificationsController(
    ApplicationDbContext db,
    NotificationCampaignService campaigns,
    NotificationAudienceService audienceService,
    FcmPushService fcmPushService) : ControllerBase
{
    [HttpGet("overview")]
    public async Task<ActionResult<NotificationOverviewDto>> Overview(CancellationToken ct)
    {
        var statuses = await db.NotificationCampaigns
            .GroupBy(c => c.Status)
            .Select(g => new { Status = g.Key, Count = g.Count() })
            .ToListAsync(ct);

        int Count(string status) =>
            statuses.FirstOrDefault(s => s.Status == status)?.Count ?? 0;

        var failedDeliveries = await db.NotificationDeliveries
            .CountAsync(d => d.DeliveryStatus == NotificationDeliveryStatuses.Failed, ct);

        return Ok(new NotificationOverviewDto
        {
            Total = statuses.Sum(s => s.Count),
            Draft = Count(NotificationStatuses.Draft),
            Scheduled = Count(NotificationStatuses.Scheduled),
            Published = Count(NotificationStatuses.Published) + Count(NotificationStatuses.Publishing),
            Paused = Count(NotificationStatuses.Paused),
            FailedDeliveries = failedDeliveries,
        });
    }

    [HttpGet]
    public async Task<ActionResult<IEnumerable<NotificationCampaignDto>>> List(
        [FromQuery] string? status,
        [FromQuery] string? search,
        [FromQuery] string? category,
        CancellationToken ct)
    {
        var query = db.NotificationCampaigns
            .AsNoTracking()
            .Include(c => c.Template)
            .AsQueryable();

        if (!string.IsNullOrWhiteSpace(status))
            query = query.Where(c => c.Status == status);

        if (!string.IsNullOrWhiteSpace(category))
            query = query.Where(c => c.Category == category);

        if (!string.IsNullOrWhiteSpace(search))
        {
            var term = search.Trim();
            query = query.Where(c =>
                c.Title.Contains(term) ||
                c.Message.Contains(term) ||
                c.Category.Contains(term));
        }

        var items = await query
            .OrderByDescending(c => c.CreatedAtUtc)
            .Take(200)
            .ToListAsync(ct);

        return Ok(items.Select(c => NotificationCampaignDto.From(c)));
    }

    [HttpGet("{id:int}")]
    public async Task<ActionResult<NotificationCampaignDto>> Get(int id, CancellationToken ct)
    {
        var campaign = await db.NotificationCampaigns
            .AsNoTracking()
            .Include(c => c.Template)
            .FirstOrDefaultAsync(c => c.Id == id, ct);
        if (campaign is null)
            return NotFound(new { message = "Notification not found." });

        var stats = await BuildStatsAsync(id, ct);
        return Ok(NotificationCampaignDto.From(campaign, stats: stats));
    }

    [HttpPost]
    public async Task<ActionResult<NotificationCampaignDto>> Create(
        [FromBody] SaveNotificationRequest request,
        CancellationToken ct)
    {
        try
        {
            var created = await campaigns.CreateDraftAsync(request.ToInput(), AdminId(), ct);
            return Created($"/api/admin/notifications/{created.Id}",
                NotificationCampaignDto.From(created));
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
    }

    [HttpPut("{id:int}")]
    public async Task<ActionResult<NotificationCampaignDto>> Update(
        int id,
        [FromBody] SaveNotificationRequest request,
        CancellationToken ct)
    {
        try
        {
            var updated = await campaigns.UpdateDraftAsync(id, request.ToInput(), ct);
            if (updated is null)
                return NotFound(new { message = "Notification not found." });
            return Ok(NotificationCampaignDto.From(updated));
        }
        catch (ArgumentException ex)
        {
            return BadRequest(new { message = ex.Message });
        }
        catch (InvalidOperationException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpPost("{id:int}/duplicate")]
    public async Task<ActionResult<NotificationCampaignDto>> Duplicate(int id, CancellationToken ct)
    {
        var copy = await campaigns.DuplicateAsync(id, AdminId(), ct);
        if (copy is null)
            return NotFound(new { message = "Notification not found." });
        return Ok(NotificationCampaignDto.From(copy));
    }

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        try
        {
            await campaigns.DeleteDraftAsync(id, ct);
            return NoContent();
        }
        catch (KeyNotFoundException)
        {
            return NotFound(new { message = "Notification not found." });
        }
        catch (InvalidOperationException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpPost("{id:int}/publish")]
    public async Task<ActionResult<NotificationCampaignDto>> Publish(int id, CancellationToken ct)
    {
        try
        {
            var campaign = await campaigns.PublishNowAsync(id, ct);
            var stats = await BuildStatsAsync(id, ct);
            return Ok(NotificationCampaignDto.From(campaign, stats: stats));
        }
        catch (KeyNotFoundException)
        {
            return NotFound(new { message = "Notification not found." });
        }
        catch (InvalidOperationException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpPost("{id:int}/schedule")]
    public async Task<ActionResult<NotificationCampaignDto>> Schedule(int id, CancellationToken ct)
    {
        try
        {
            var campaign = await campaigns.ScheduleAsync(id, ct);
            return Ok(NotificationCampaignDto.From(campaign));
        }
        catch (KeyNotFoundException)
        {
            return NotFound(new { message = "Notification not found." });
        }
        catch (InvalidOperationException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpPost("{id:int}/pause")]
    public async Task<ActionResult<NotificationCampaignDto>> Pause(int id, CancellationToken ct) =>
        await Lifecycle(id, () => campaigns.PauseAsync(id, ct), ct);

    [HttpPost("{id:int}/resume")]
    public async Task<ActionResult<NotificationCampaignDto>> Resume(int id, CancellationToken ct) =>
        await Lifecycle(id, () => campaigns.ResumeAsync(id, ct), ct);

    [HttpPost("{id:int}/cancel")]
    public async Task<ActionResult<NotificationCampaignDto>> Cancel(int id, CancellationToken ct) =>
        await Lifecycle(id, () => campaigns.CancelAsync(id, ct), ct);

    [HttpGet("{id:int}/deliveries")]
    public async Task<ActionResult<IEnumerable<NotificationDeliveryDto>>> Deliveries(
        int id,
        CancellationToken ct)
    {
        var exists = await db.NotificationCampaigns.AnyAsync(c => c.Id == id, ct);
        if (!exists)
            return NotFound(new { message = "Notification not found." });

        var rows = await db.NotificationDeliveries
            .AsNoTracking()
            .Where(d => d.CampaignId == id)
            .OrderByDescending(d => d.Id)
            .Take(500)
            .ToListAsync(ct);

        return Ok(rows.Select(NotificationDeliveryDto.From));
    }

    [HttpPost("{id:int}/retry-failed")]
    public async Task<ActionResult<object>> RetryFailed(int id, CancellationToken ct)
    {
        try
        {
            var count = await campaigns.RetryFailedDeliveriesAsync(id, ct);
            return Ok(new { retried = count });
        }
        catch (KeyNotFoundException)
        {
            return NotFound(new { message = "Notification not found." });
        }
        catch (InvalidOperationException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    [HttpPost("audience-count")]
    public async Task<ActionResult<AudienceCountResponse>> AudienceCount(
        [FromBody] AudienceCountRequest request,
        CancellationToken ct)
    {
        var audience = request.Audience ?? new AudienceConfig();
        var count = await audienceService.EstimateCountAsync(audience, ct);
        return Ok(new AudienceCountResponse
        {
            EstimatedRecipients = count,
            PushProviderConfigured = fcmPushService.IsConfigured,
        });
    }

    async Task<ActionResult<NotificationCampaignDto>> Lifecycle(
        int id,
        Func<Task<NotificationCampaign>> action,
        CancellationToken ct)
    {
        try
        {
            var campaign = await action();
            return Ok(NotificationCampaignDto.From(campaign));
        }
        catch (KeyNotFoundException)
        {
            return NotFound(new { message = "Notification not found." });
        }
        catch (InvalidOperationException ex)
        {
            return Conflict(new { message = ex.Message });
        }
    }

    async Task<DeliveryStats> BuildStatsAsync(int campaignId, CancellationToken ct)
    {
        var deliveries = await db.NotificationDeliveries
            .AsNoTracking()
            .Where(d => d.CampaignId == campaignId)
            .GroupBy(d => d.DeliveryStatus)
            .Select(g => new { Status = g.Key, Count = g.Count() })
            .ToListAsync(ct);

        int D(string status) => deliveries.FirstOrDefault(x => x.Status == status)?.Count ?? 0;

        var read = await db.DeviceNotifications
            .CountAsync(n => n.CampaignId == campaignId && n.IsRead, ct);
        var unread = await db.DeviceNotifications
            .CountAsync(n => n.CampaignId == campaignId && !n.IsRead, ct);

        return new DeliveryStats
        {
            Intended = deliveries.Sum(x => x.Count),
            Queued = D(NotificationDeliveryStatuses.Queued),
            Sent = D(NotificationDeliveryStatuses.SentToProvider),
            Failed = D(NotificationDeliveryStatuses.Failed),
            Skipped = D(NotificationDeliveryStatuses.SkippedNoProvider),
            Read = read,
            Unread = unread,
        };
    }

    int AdminId()
    {
        var raw = User.FindFirstValue(ClaimTypes.NameIdentifier);
        return int.TryParse(raw, out var id) ? id : 0;
    }
}
