using Community.Api.Data;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace communityApi.Migrations;

[DbContext(typeof(ApplicationDbContext))]
[Migration("20261210221500_AddContactCategories")]
public sealed class AddContactCategories : Migration
{
    protected override void Up(MigrationBuilder migrationBuilder)
    {
        migrationBuilder.CreateTable(
            name: "ContactCategories",
            columns: table => new
            {
                Code = table.Column<string>(type: "nvarchar(50)", maxLength: 50, nullable: false),
                Name = table.Column<string>(type: "nvarchar(50)", maxLength: 50, nullable: false),
                NormalizedName = table.Column<string>(type: "nvarchar(100)", maxLength: 100, nullable: false),
                SortOrder = table.Column<int>(type: "int", nullable: false)
            },
            constraints: table => table.PrimaryKey("PK_ContactCategories", x => x.Code));

        migrationBuilder.CreateIndex(
            name: "IX_ContactCategories_NormalizedName",
            table: "ContactCategories",
            column: "NormalizedName",
            unique: true);

        // Add categories without modifying any existing contact.
        migrationBuilder.InsertData(
            table: "ContactCategories",
            columns: new[] { "Code", "Name", "NormalizedName", "SortOrder" },
            columnTypes: new[] { "nvarchar(50)", "nvarchar(50)", "nvarchar(100)", "int" },
            values: new object[,]
            {
                { "Emergency", "Emergency", "EMERGENCY", 10 },
                { "Security", "Security", "SECURITY", 20 },
                { "Maintenance", "Maintenance", "MAINTENANCE", 30 },
                { "Water", "Water", "WATER", 40 },
                { "Shuttle", "Shuttle", "SHUTTLE", 50 },
                { "BusinessContacts", "Business Contacts", "BUSINESS CONTACTS", 60 }
            });
    }

    protected override void Down(MigrationBuilder migrationBuilder) =>
        migrationBuilder.DropTable("ContactCategories");
}
