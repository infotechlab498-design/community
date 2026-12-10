using Community.Api.Data;
using Community.Api.DTOs;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Controllers;

[ApiController]
[Route("api/contacts")]
public sealed class ContactsController(ApplicationDbContext context) : ControllerBase
{
    [HttpGet("categories")]
    [AllowAnonymous]
    public async Task<ActionResult<List<ContactCategoryDto>>> GetCategories(CancellationToken ct)
    {
        var categories = await context.ContactCategories.AsNoTracking()
            .OrderBy(x => x.SortOrder)
            .ThenBy(x => x.Name)
            .ThenBy(x => x.Code)
            .ToListAsync(ct);

        return Ok(categories.Select(ContactCategoryDto.From).ToList());
    }

    [HttpGet]
    [AllowAnonymous]
    public async Task<ActionResult<List<ContactDto>>> GetContacts(
        [FromQuery] string? category,
        CancellationToken ct)
    {
        var query = context.Contacts.AsNoTracking();

        if (!string.IsNullOrWhiteSpace(category))
            query = query.Where(x => x.Category == category);

        var contacts = await query
            .OrderBy(x => x.Category)
            .ThenBy(x => x.SortOrder)
            .ToListAsync(ct);

        return Ok(contacts.Select(ContactDto.From).ToList());
    }
}
