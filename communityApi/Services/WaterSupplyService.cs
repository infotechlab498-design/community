using System.Text.RegularExpressions;
using Community.Api.Data;
using Community.Api.DTOs.WaterSupply;
using Community.Api.Models.WaterSupply;
using Microsoft.EntityFrameworkCore;

namespace Community.Api.Services;

public sealed class WaterSupplyService(ApplicationDbContext db)
{
    public static readonly string[] SocietyOrder = ["oleander", "lilly"];

    /// Oleander uses A–E; Lilly uses A/B/C/E (no Block D).
    public static readonly string[] OleanderLetters = ["A", "B", "C", "D", "E"];
    public static readonly string[] LillyLetters = ["A", "B", "C", "E"];

    private static readonly Regex LetterOnly = new(
        @"^[A-E]$", RegexOptions.IgnoreCase | RegexOptions.Compiled);

    private static readonly Regex CompositeBlock = new(
        @"^(OLE|LIL)-([A-E])$", RegexOptions.IgnoreCase | RegexOptions.Compiled);

    public static string[] LettersForSociety(string societyId) =>
        NormalizeSocietyId(societyId) switch
        {
            "oleander" => OleanderLetters,
            "lilly" => LillyLetters,
            _ => throw new ArgumentException("Unknown society."),
        };

    public async Task<List<WaterSupplySocietyDto>> GetSocietiesAsync(
        CancellationToken ct)
    {
        var items = await db.WaterSupplySocieties
            .AsNoTracking()
            .ToListAsync(ct);

        return items
            .OrderBy(s => Array.IndexOf(SocietyOrder, s.Id) is var i && i >= 0 ? i : 99)
            .ThenBy(s => s.Name)
            .Select(s => new WaterSupplySocietyDto(s.Id, s.Name))
            .ToList();
    }

    public async Task<List<WaterSupplyBlockDto>> GetBlocksAsync(
        string? societyId,
        CancellationToken ct)
    {
        var query = db.WaterSupplyBlocks.AsNoTracking().AsQueryable();

        if (!string.IsNullOrWhiteSpace(societyId))
        {
            var sid = NormalizeSocietyId(societyId);
            query = query.Where(x => x.SocietyId == sid);
        }

        var blocks = await query
            .OrderBy(x => x.SocietyId)
            .ThenBy(x => x.Letter)
            .Select(x => new WaterSupplyBlockDto(
                x.Id, x.Name, x.SocietyId, x.Letter))
            .ToListAsync(ct);

        // Hide Lilly Block D even if an older seed left LIL-D in the database.
        return blocks
            .Where(b =>
                !string.Equals(b.SocietyId, "lilly", StringComparison.OrdinalIgnoreCase) ||
                !string.Equals(b.Letter, "D", StringComparison.OrdinalIgnoreCase))
            .ToList();
    }

    public async Task<WaterSupplyMonthDto?> GetMonthAsync(
        string societyId,
        int year,
        int month,
        bool includeDraft,
        CancellationToken ct)
    {
        var sid = NormalizeSocietyId(societyId);

        var society = await db.WaterSupplySocieties
            .AsNoTracking()
            .FirstOrDefaultAsync(x => x.Id == sid, ct);

        if (society is null)
            return null;

        var blocks = await GetBlocksAsync(sid, ct);

        var query = db.WaterSupplySchedules
            .AsNoTracking()
            .Where(x =>
                x.SocietyId == sid &&
                x.Year == year &&
                x.Month == month);

        if (!includeDraft)
            query = query.Where(x => x.IsPublished);

        var schedule = await query
            .Include(x => x.Days)
                .ThenInclude(x => x.BlockAssignments)
            .FirstOrDefaultAsync(ct);

        if (schedule is null)
        {
            // Resident published lookup stays 404/null. Admin draft mode gets an
            // empty editable month shell so PUT can create the calendar.
            if (!includeDraft)
                return null;

            return EmptyMonthDto(sid, society.Name, year, month, blocks);
        }

        var days = schedule.Days
            .OrderBy(x => x.Date)
            .Select(x => new WaterSupplyDayDto(
                DateOnly.FromDateTime(x.Date),
                x.BlockAssignments
                    .Select(a => a.BlockId)
                    .Where(id => !IsHiddenLillyD(sid, id))
                    .OrderBy(id => id)
                    .ToList()))
            .ToList();

        return new WaterSupplyMonthDto(
            sid,
            society.Name,
            schedule.Year,
            schedule.Month,
            schedule.IsPublished,
            schedule.PublishedAtUtc,
            blocks,
            days);
    }

    public async Task SaveDraftAsync(
        SaveWaterSupplyMonthRequest request,
        CancellationToken ct)
    {
        var sid = NormalizeSocietyId(request.SocietyId);

        var societyExists = await db.WaterSupplySocieties
            .AnyAsync(x => x.Id == sid, ct);
        if (!societyExists)
            throw new InvalidOperationException("Unknown society.");

        var allowedIds = await db.WaterSupplyBlocks
            .Where(x => x.SocietyId == sid)
            .Select(x => x.Id)
            .ToListAsync(ct);

        if (allowedIds.Count == 0)
        {
            throw new InvalidOperationException(
                $"No water blocks are configured for society '{sid}'. Restart the API to seed OLE/LIL blocks.");
        }

        var allowed = allowedIds.ToHashSet(StringComparer.OrdinalIgnoreCase);
        var invalid = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
        var normalizedDays = new List<(DateOnly Date, List<string> BlockIds)>();

        foreach (var day in request.Days)
        {
            var resolved = new List<string>();
            foreach (var raw in day.ActiveBlockIds)
            {
                // Lilly has no Block D — ignore rather than failing the save.
                if (IsHiddenLillyD(sid, raw))
                    continue;

                var mapped = ResolveBlockId(sid, raw, allowed);
                if (mapped is null)
                    invalid.Add(raw);
                else
                    resolved.Add(mapped);
            }

            normalizedDays.Add((
                day.Date,
                resolved.Distinct(StringComparer.OrdinalIgnoreCase).ToList()));
        }

        if (invalid.Count > 0)
        {
            throw new InvalidOperationException(
                $"One or more block IDs do not belong to society '{sid}': {string.Join(", ", invalid)}. " +
                $"Expected ids like {BlockIdFor(sid, "A")} … {BlockIdFor(sid, "E")} (or letter A–E).");
        }

        await using var transaction =
            await db.Database.BeginTransactionAsync(ct);

        var schedule = await db.WaterSupplySchedules
            .Include(x => x.Days)
                .ThenInclude(x => x.BlockAssignments)
            .FirstOrDefaultAsync(
                x => x.SocietyId == sid &&
                     x.Year == request.Year &&
                     x.Month == request.Month, ct);

        if (schedule?.IsPublished == true)
        {
            throw new InvalidOperationException(
                "This month is published. Unpublish it before editing.");
        }

        if (schedule is null)
        {
            schedule = new WaterSupplySchedule
            {
                SocietyId = sid,
                Year = request.Year,
                Month = request.Month
            };
            db.WaterSupplySchedules.Add(schedule);
        }
        else
        {
            db.WaterSupplyDayBlocks.RemoveRange(
                schedule.Days.SelectMany(x => x.BlockAssignments));
            db.WaterSupplyDays.RemoveRange(schedule.Days);
            schedule.Days.Clear();
        }

        foreach (var input in normalizedDays.OrderBy(x => x.Date))
        {
            var day = new WaterSupplyDay
            {
                Date = input.Date.ToDateTime(
                    TimeOnly.MinValue, DateTimeKind.Utc),
                BlockAssignments = input.BlockIds
                    .Select(id => new WaterSupplyDayBlock { BlockId = id })
                    .ToList()
            };

            schedule.Days.Add(day);
        }

        schedule.UpdatedAtUtc = DateTime.UtcNow;
        schedule.IsPublished = false;
        schedule.PublishedAtUtc = null;

        await db.SaveChangesAsync(ct);
        await transaction.CommitAsync(ct);
    }

    public async Task<bool> PublishAsync(
        string societyId, int year, int month, CancellationToken ct)
    {
        var sid = NormalizeSocietyId(societyId);

        var schedule = await db.WaterSupplySchedules
            .Include(x => x.Days)
            .FirstOrDefaultAsync(
                x => x.SocietyId == sid &&
                     x.Year == year &&
                     x.Month == month, ct);

        if (schedule is null)
            return false;

        var expectedDays = DateTime.DaysInMonth(year, month);

        if (schedule.Days.Count != expectedDays)
        {
            throw new InvalidOperationException(
                "Save the complete monthly calendar before publishing.");
        }

        schedule.IsPublished = true;
        schedule.PublishedAtUtc = DateTime.UtcNow;
        schedule.UpdatedAtUtc = DateTime.UtcNow;

        await db.SaveChangesAsync(ct);
        return true;
    }

    public async Task<bool> UnpublishAsync(
        string societyId, int year, int month, CancellationToken ct)
    {
        var sid = NormalizeSocietyId(societyId);

        var schedule = await db.WaterSupplySchedules
            .FirstOrDefaultAsync(
                x => x.SocietyId == sid &&
                     x.Year == year &&
                     x.Month == month, ct);

        if (schedule is null)
            return false;

        schedule.IsPublished = false;
        schedule.PublishedAtUtc = null;
        schedule.UpdatedAtUtc = DateTime.UtcNow;

        await db.SaveChangesAsync(ct);
        return true;
    }

    public static string NormalizeSocietyId(string societyId) =>
        societyId.Trim().ToLowerInvariant();

    private static bool IsHiddenLillyD(string societyId, string raw)
    {
        if (!string.Equals(NormalizeSocietyId(societyId), "lilly",
                StringComparison.Ordinal))
            return false;

        var id = raw.Trim();
        return string.Equals(id, "D", StringComparison.OrdinalIgnoreCase) ||
               string.Equals(id, "LIL-D", StringComparison.OrdinalIgnoreCase);
    }

    public static string BlockIdFor(string societyId, string letter)
    {
        var prefix = NormalizeSocietyId(societyId) switch
        {
            "oleander" => "OLE",
            "lilly" => "LIL",
            _ => throw new ArgumentException("Unknown society."),
        };
        return $"{prefix}-{letter.Trim().ToUpperInvariant()}";
    }

    /// Accepts `OLE-A` / `LIL-A`, letter `A`, or a mismatched society composite
    /// (uses the letter and remaps to the active society).
    public static string? ResolveBlockId(
        string societyId,
        string raw,
        ISet<string> allowedIds)
    {
        if (string.IsNullOrWhiteSpace(raw))
            return null;

        var id = raw.Trim();

        if (allowedIds.Contains(id))
        {
            return allowedIds.First(existing =>
                string.Equals(existing, id, StringComparison.OrdinalIgnoreCase));
        }

        string? letter = null;
        if (LetterOnly.IsMatch(id))
        {
            letter = id.ToUpperInvariant();
        }
        else
        {
            var match = CompositeBlock.Match(id);
            if (match.Success)
                letter = match.Groups[2].Value.ToUpperInvariant();
        }

        if (letter is null)
            return null;

        // Lilly has no Block D — treat as unset rather than remapping.
        var allowedLetters = LettersForSociety(societyId);
        if (!allowedLetters.Contains(letter, StringComparer.OrdinalIgnoreCase))
            return null;

        var composite = BlockIdFor(societyId, letter);
        if (!allowedIds.Contains(composite))
            return null;

        return allowedIds.First(existing =>
            string.Equals(existing, composite, StringComparison.OrdinalIgnoreCase));
    }

    private static WaterSupplyMonthDto EmptyMonthDto(
        string societyId,
        string societyName,
        int year,
        int month,
        IReadOnlyList<WaterSupplyBlockDto> blocks)
    {
        var daysInMonth = DateTime.DaysInMonth(year, month);
        var days = Enumerable.Range(1, daysInMonth)
            .Select(day => new WaterSupplyDayDto(
                new DateOnly(year, month, day),
                Array.Empty<string>()))
            .ToList();

        return new WaterSupplyMonthDto(
            societyId,
            societyName,
            year,
            month,
            IsPublished: false,
            PublishedAtUtc: null,
            blocks,
            days);
    }
}
