using Community.Api.Data;
using Community.Api.DTOs;
using Community.Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Controllers.Admin;

[ApiController]
[Route("api/admin/contacts")]
[Authorize(Roles = "Admin")]
public sealed class AdminContactsController(ApplicationDbContext context) : ControllerBase
{
    [HttpPost]
    public async Task<ActionResult<ContactDto>> Create(
        [FromBody] SaveContactRequest request,
        CancellationToken ct)
    {
        var contact = new Contact { Category = "", Name = "" };
        var categoryCode = await FindCategoryCode(request.Category, ct);
        if (categoryCode is null)
            return BadRequest(new { message = "Select an existing contact category." });

        request.ApplyTo(contact, categoryCode);

        context.Contacts.Add(contact);
        await context.SaveChangesAsync(ct);

        return Created($"/api/contacts/{contact.Id}", ContactDto.From(contact));
    }

    [HttpPut("{id:int}")]
    public async Task<ActionResult<ContactDto>> Update(
        int id,
        [FromBody] SaveContactRequest request,
        CancellationToken ct)
    {
        var contact = await context.Contacts.FindAsync([id], ct);
        if (contact is null)
            return NotFound(new { message = "Contact not found." });

        var categoryCode = await FindCategoryCode(request.Category, ct);
        if (categoryCode is null)
            return BadRequest(new { message = "Select an existing contact category." });

        request.ApplyTo(contact, categoryCode);
        await context.SaveChangesAsync(ct);

        return Ok(ContactDto.From(contact));
    }

    private Task<string?> FindCategoryCode(string code, CancellationToken ct) =>
        context.ContactCategories.AsNoTracking()
            .Where(x => x.Code == code.Trim())
            .Select(x => (string?)x.Code)
            .SingleOrDefaultAsync(ct);

    [HttpDelete("{id:int}")]
    public async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        var contact = await context.Contacts.FindAsync([id], ct);
        if (contact is null)
            return NotFound(new { message = "Contact not found." });

        context.Contacts.Remove(contact);
        await context.SaveChangesAsync(ct);

        return NoContent();
    }
}
