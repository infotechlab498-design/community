using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace communityApi.Migrations
{
    /// <inheritdoc />
    public partial class WaterSupplySocieties : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropIndex(
                name: "IX_WaterSupplySchedules_Year_Month",
                table: "WaterSupplySchedules");

            migrationBuilder.CreateTable(
                name: "WaterSupplySocieties",
                columns: table => new
                {
                    Id = table.Column<string>(type: "nvarchar(20)", maxLength: 20, nullable: false),
                    Name = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false)
                },
                constraints: table =>
                {
                    table.PrimaryKey("PK_WaterSupplySocieties", x => x.Id);
                });

            migrationBuilder.Sql("""
                INSERT INTO WaterSupplySocieties (Id, Name) VALUES
                (N'oleander', N'Oleander'),
                (N'lilly', N'Lilly');
                """);

            migrationBuilder.AddColumn<string>(
                name: "SocietyId",
                table: "WaterSupplySchedules",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: true);

            migrationBuilder.Sql("""
                UPDATE WaterSupplySchedules SET SocietyId = N'lilly' WHERE SocietyId IS NULL OR SocietyId = N'';
                """);

            migrationBuilder.AlterColumn<string>(
                name: "SocietyId",
                table: "WaterSupplySchedules",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "nvarchar(20)",
                oldMaxLength: 20,
                oldNullable: true);

            migrationBuilder.DropForeignKey(
                name: "FK_WaterSupplyDayBlocks_WaterSupplyBlocks_BlockId",
                table: "WaterSupplyDayBlocks");

            migrationBuilder.AddColumn<string>(
                name: "Letter",
                table: "WaterSupplyBlocks",
                type: "nvarchar(1)",
                maxLength: 1,
                nullable: true);

            migrationBuilder.AddColumn<string>(
                name: "SocietyId",
                table: "WaterSupplyBlocks",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: true);

            // Remap legacy single-letter blocks A/B/C/D/E → LIL-* (Lilly).
            migrationBuilder.Sql("""
                UPDATE WaterSupplyDayBlocks
                SET BlockId = N'LIL-' + BlockId
                WHERE BlockId IN (N'A', N'B', N'C', N'D', N'E');

                IF OBJECT_ID(N'DevicePushTokens', N'U') IS NOT NULL
                BEGIN
                    UPDATE DevicePushTokens
                    SET PreferredBlockId = N'LIL-' + PreferredBlockId
                    WHERE PreferredBlockId IN (N'A', N'B', N'C', N'D', N'E');
                END

                UPDATE WaterSupplyBlocks
                SET
                    SocietyId = N'lilly',
                    Letter = Id,
                    Name = CASE
                        WHEN Name IS NULL OR LTRIM(RTRIM(Name)) = N'' THEN N'Lilly Block ' + Id
                        WHEN Name NOT LIKE N'Lilly%' THEN N'Lilly Block ' + Id
                        ELSE Name
                    END,
                    Id = N'LIL-' + Id
                WHERE Id IN (N'A', N'B', N'C', N'D', N'E');
                """);

            // Ensure full A–E for both societies (idempotent insert).
            migrationBuilder.Sql("""
                INSERT INTO WaterSupplyBlocks (Id, SocietyId, Letter, Name)
                SELECT v.Id, v.SocietyId, v.Letter, v.Name
                FROM (VALUES
                    (N'OLE-A', N'oleander', N'A', N'Oleander Block A'),
                    (N'OLE-B', N'oleander', N'B', N'Oleander Block B'),
                    (N'OLE-C', N'oleander', N'C', N'Oleander Block C'),
                    (N'OLE-D', N'oleander', N'D', N'Oleander Block D'),
                    (N'OLE-E', N'oleander', N'E', N'Oleander Block E'),
                    (N'LIL-A', N'lilly', N'A', N'Lilly Block A'),
                    (N'LIL-B', N'lilly', N'B', N'Lilly Block B'),
                    (N'LIL-C', N'lilly', N'C', N'Lilly Block C'),
                    (N'LIL-E', N'lilly', N'E', N'Lilly Block E')
                ) AS v(Id, SocietyId, Letter, Name)
                WHERE NOT EXISTS (
                    SELECT 1 FROM WaterSupplyBlocks b WHERE b.Id = v.Id
                );
                """);

            migrationBuilder.AlterColumn<string>(
                name: "Letter",
                table: "WaterSupplyBlocks",
                type: "nvarchar(1)",
                maxLength: 1,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "nvarchar(1)",
                oldMaxLength: 1,
                oldNullable: true);

            migrationBuilder.AlterColumn<string>(
                name: "SocietyId",
                table: "WaterSupplyBlocks",
                type: "nvarchar(20)",
                maxLength: 20,
                nullable: false,
                oldClrType: typeof(string),
                oldType: "nvarchar(20)",
                oldMaxLength: 20,
                oldNullable: true);

            migrationBuilder.CreateIndex(
                name: "IX_WaterSupplySchedules_SocietyId_Year_Month",
                table: "WaterSupplySchedules",
                columns: new[] { "SocietyId", "Year", "Month" },
                unique: true);

            migrationBuilder.CreateIndex(
                name: "IX_WaterSupplyBlocks_SocietyId_Letter",
                table: "WaterSupplyBlocks",
                columns: new[] { "SocietyId", "Letter" },
                unique: true);

            migrationBuilder.AddForeignKey(
                name: "FK_WaterSupplyBlocks_WaterSupplySocieties_SocietyId",
                table: "WaterSupplyBlocks",
                column: "SocietyId",
                principalTable: "WaterSupplySocieties",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_WaterSupplySchedules_WaterSupplySocieties_SocietyId",
                table: "WaterSupplySchedules",
                column: "SocietyId",
                principalTable: "WaterSupplySocieties",
                principalColumn: "Id",
                onDelete: ReferentialAction.Restrict);

            migrationBuilder.AddForeignKey(
                name: "FK_WaterSupplyDayBlocks_WaterSupplyBlocks_BlockId",
                table: "WaterSupplyDayBlocks",
                column: "BlockId",
                principalTable: "WaterSupplyBlocks",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropForeignKey(
                name: "FK_WaterSupplyDayBlocks_WaterSupplyBlocks_BlockId",
                table: "WaterSupplyDayBlocks");

            migrationBuilder.DropForeignKey(
                name: "FK_WaterSupplyBlocks_WaterSupplySocieties_SocietyId",
                table: "WaterSupplyBlocks");

            migrationBuilder.DropForeignKey(
                name: "FK_WaterSupplySchedules_WaterSupplySocieties_SocietyId",
                table: "WaterSupplySchedules");

            migrationBuilder.DropIndex(
                name: "IX_WaterSupplySchedules_SocietyId_Year_Month",
                table: "WaterSupplySchedules");

            migrationBuilder.DropIndex(
                name: "IX_WaterSupplyBlocks_SocietyId_Letter",
                table: "WaterSupplyBlocks");

            migrationBuilder.Sql("""
                DELETE FROM WaterSupplyDayBlocks
                WHERE BlockId LIKE N'OLE-%';

                UPDATE WaterSupplyDayBlocks
                SET BlockId = RIGHT(BlockId, 1)
                WHERE BlockId LIKE N'LIL-%';

                IF OBJECT_ID(N'DevicePushTokens', N'U') IS NOT NULL
                BEGIN
                    UPDATE DevicePushTokens
                    SET PreferredBlockId = RIGHT(PreferredBlockId, 1)
                    WHERE PreferredBlockId LIKE N'LIL-%' OR PreferredBlockId LIKE N'OLE-%';
                END

                DELETE FROM WaterSupplyBlocks
                WHERE Id LIKE N'OLE-%';

                UPDATE WaterSupplyBlocks
                SET Id = RIGHT(Id, 1)
                WHERE Id LIKE N'LIL-%';
                """);

            migrationBuilder.DropColumn(
                name: "SocietyId",
                table: "WaterSupplySchedules");

            migrationBuilder.DropColumn(
                name: "Letter",
                table: "WaterSupplyBlocks");

            migrationBuilder.DropColumn(
                name: "SocietyId",
                table: "WaterSupplyBlocks");

            migrationBuilder.DropTable(
                name: "WaterSupplySocieties");

            migrationBuilder.AddForeignKey(
                name: "FK_WaterSupplyDayBlocks_WaterSupplyBlocks_BlockId",
                table: "WaterSupplyDayBlocks",
                column: "BlockId",
                principalTable: "WaterSupplyBlocks",
                principalColumn: "Id",
                onDelete: ReferentialAction.Cascade);

            migrationBuilder.CreateIndex(
                name: "IX_WaterSupplySchedules_Year_Month",
                table: "WaterSupplySchedules",
                columns: new[] { "Year", "Month" },
                unique: true);
        }
    }
}
