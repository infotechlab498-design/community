using Community.Api.Data;
using Community.Api.DTOs.WaterSupply;
using Community.Api.Models.WaterSupply;
using Community.Api.Services;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Xunit;

namespace Community.Api.Tests;

public class WaterSupplyBlockDTests
{
    [Fact]
    public async Task Lilly_D_draft_can_be_edited_published_and_read_without_changing_Oleander()
    {
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync();
        var options = new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseSqlite(connection).Options;
        const int year = 2026, month = 12;
        var ct = CancellationToken.None;

        static SaveWaterSupplyMonthRequest Calendar(string society, int? remove = null) => new()
        {
            SocietyId = society,
            Year = year,
            Month = month,
            Days = Enumerable.Range(1, DateTime.DaysInMonth(year, month))
                .Select(day => new SaveWaterSupplyDayDto
                {
                    Date = new DateOnly(year, month, day),
                    ActiveBlockIds = day % 2 == 0 && day != remove
                        ? [WaterSupplyService.BlockIdFor(society, "D")]
                        : [],
                }).ToList(),
        };

        await using (var db = new ApplicationDbContext(options))
        {
            await db.Database.EnsureCreatedAsync(ct);
            foreach (var id in new[] { "lilly", "oleander" })
            {
                db.WaterSupplySocieties.Add(new WaterSupplySociety { Id = id, Name = id });
                foreach (var letter in WaterSupplyService.LettersForSociety(id))
                    db.WaterSupplyBlocks.Add(new WaterSupplyBlock
                    {
                        Id = WaterSupplyService.BlockIdFor(id, letter),
                        SocietyId = id, Letter = letter, Name = $"{id} Block {letter}"
                    });
            }
            await db.SaveChangesAsync(ct);
            var service = new WaterSupplyService(db);
            await service.SaveDraftAsync(Calendar("oleander"), ct);
            Assert.True(await service.PublishAsync("oleander", year, month, ct));
            await service.SaveDraftAsync(Calendar("lilly"), ct);

            Assert.Null(await service.GetMonthAsync("lilly", year, month, false, ct));
            var draft = Assert.IsType<WaterSupplyMonthDto>(
                await service.GetMonthAsync("lilly", year, month, true, ct));
            Assert.Contains(draft.Blocks, block => block.Id == "LIL-D");
            Assert.Contains("LIL-D", draft.Days[1].ActiveBlockIds);

            await service.SaveDraftAsync(Calendar("lilly", remove: 2), ct);
            Assert.True(await service.PublishAsync("lilly", year, month, ct));
        }

        await using (var db = new ApplicationDbContext(options))
        {
            var service = new WaterSupplyService(db);
            var lilly = Assert.IsType<WaterSupplyMonthDto>(
                await service.GetMonthAsync("lilly", year, month, false, ct));
            Assert.Empty(lilly.Days[1].ActiveBlockIds);
            Assert.Equal(new[] { "LIL-D" }, lilly.Days[3].ActiveBlockIds);

            var oleander = Assert.IsType<WaterSupplyMonthDto>(
                await service.GetMonthAsync("oleander", year, month, false, ct));
            Assert.Equal(new[] { "OLE-D" }, oleander.Days[1].ActiveBlockIds);
        }
    }
}
