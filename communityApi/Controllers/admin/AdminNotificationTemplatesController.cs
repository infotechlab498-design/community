using Community.Api.Data;
using Community.Api.DTOs.Notifications;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Controllers.Admin;

[ApiController]
[Route("api/admin/notification-templates")]
[Authorize(Roles = "Admin")]
public sealed class AdminNotificationTemplatesController(ApplicationDbContext db) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<IEnumerable<NotificationTemplateDto>>> List(CancellationToken ct)
    {
        var items = await db.NotificationTemplates
            .AsNoTracking()
            .Where(t => t.IsActive)
            .OrderBy(t => t.SortOrder)
            .ThenBy(t => t.TemplateName)
            .ToListAsync(ct);

        return Ok(items.Select(NotificationTemplateDto.From));
    }
}
