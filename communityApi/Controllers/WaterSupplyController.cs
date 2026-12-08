using Community.Api.DTOs.WaterSupply;
using Community.Api.Services;
using Microsoft.AspNetCore.Mvc;

namespace Community.Api.Controllers;

[ApiController]
[Route("api/water-supply")]
public sealed class WaterSupplyController(
    WaterSupplyService service) : ControllerBase
{
    [HttpGet("societies")]
    public async Task<ActionResult<List<WaterSupplySocietyDto>>> GetSocieties(
        CancellationToken ct)
    {
        return Ok(await service.GetSocietiesAsync(ct));
    }

    [HttpGet("blocks")]
    public async Task<ActionResult<List<WaterSupplyBlockDto>>> GetBlocks(
        [FromQuery] string? societyId,
        CancellationToken ct)
    {
        return Ok(await service.GetBlocksAsync(societyId, ct));
    }

    [HttpGet("month")]
    public async Task<ActionResult<WaterSupplyMonthDto>> GetMonth(
        [FromQuery] string societyId,
        [FromQuery] int year,
        [FromQuery] int month,
        [FromQuery] string? blockId,
        CancellationToken ct)
    {
        if (string.IsNullOrWhiteSpace(societyId))
            return BadRequest(new { message = "societyId is required." });

        if (year is < 2020 or > 2100 || month is < 1 or > 12)
            return BadRequest(new { message = "Invalid year or month." });

        var result = await service.GetMonthAsync(
            societyId, year, month, includeDraft: false, ct);

        // Unpublished months are a normal empty state (Coming soon), not a missing route.
        if (result is null)
        {
            var sid = societyId.Trim().ToLowerInvariant();
            var society = (await service.GetSocietiesAsync(ct))
                .FirstOrDefault(s => string.Equals(
                    s.Id, sid, StringComparison.OrdinalIgnoreCase));
            if (society is null)
            {
                return NotFound(new { message = "Unknown water supply society." });
            }

            var blocks = await service.GetBlocksAsync(sid, ct);
            return Ok(new WaterSupplyMonthDto(
                society.Id,
                society.Name,
                year,
                month,
                IsPublished: false,
                PublishedAtUtc: null,
                blocks,
                Days: []));
        }

        if (!string.IsNullOrWhiteSpace(blockId) &&
            !result.Blocks.Any(b =>
                string.Equals(b.Id, blockId,
                    StringComparison.OrdinalIgnoreCase)))
        {
            return BadRequest(new { message = "Unknown block ID for this society." });
        }

        if (!string.IsNullOrWhiteSpace(blockId))
        {
            result = result with
            {
                Days = result.Days.Select(day => day with
                {
                    ActiveBlockIds = day.ActiveBlockIds
                        .Where(id => string.Equals(
                            id, blockId,
                            StringComparison.OrdinalIgnoreCase))
                        .ToList()
                }).ToList()
            };
        }

        return Ok(result);
    }
}
