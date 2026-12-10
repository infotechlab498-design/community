using Community.Api.Data;
using Community.Api.DTOs;
using Community.Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.SqlClient;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Controllers.Admin;

[ApiController]
[Route("api/admin/contact-categories")]
[Authorize(Roles = "Admin")]
public sealed class AdminContactCategoriesController(ApplicationDbContext context) : ControllerBase
{
    [HttpPost]
    public async Task<ActionResult<ContactCategoryDto>> Create(
        CreateContactCategoryRequest request,
        CancellationToken ct)
    {
        var name = string.Join(" ", request.Name.Split(
            (char[]?)null, StringSplitOptions.RemoveEmptyEntries));
        if (name.Length == 0)
            return BadRequest(new { message = "Enter a category name." });

        var normalizedName = name.ToUpperInvariant();
        if (await context.ContactCategories.AnyAsync(x => x.NormalizedName == normalizedName, ct))
            return Conflict(new { message = "A category with that name already exists." });

        var category = new ContactCategory
        {
            Code = $"custom-{Guid.NewGuid():N}",
            Name = name,
            NormalizedName = normalizedName,
            SortOrder = 100
        };
        context.ContactCategories.Add(category);

        try
        {
            await context.SaveChangesAsync(ct);
        }
        catch (DbUpdateException ex) when (ex.InnerException is SqlException { Number: 2601 or 2627 })
        {
            return Conflict(new { message = "A category with that name already exists." });
        }

        return Created("/api/contacts/categories", ContactCategoryDto.From(category));
    }
}
