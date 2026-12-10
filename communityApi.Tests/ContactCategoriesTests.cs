using Community.Api.Controllers;
using Community.Api.Controllers.Admin;
using Community.Api.Data;
using Community.Api.DTOs;
using Community.Api.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.Data.Sqlite;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using Xunit;

namespace Community.Api.Tests;

public class ContactCategoriesTests
{
    [Fact]
    public async Task Admin_can_create_category_and_assign_contact_without_changing_legacy_contacts()
    {
        await using var connection = new SqliteConnection("Data Source=:memory:");
        await connection.OpenAsync();
        await using var db = new ApplicationDbContext(
            new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite(connection).Options);
        await db.Database.EnsureCreatedAsync();
        db.ContactCategories.AddRange(
            new ContactCategory { Code = "Water", Name = "Water", NormalizedName = "WATER", SortOrder = 40 },
            new ContactCategory { Code = "BusinessContacts", Name = "Business Contacts", NormalizedName = "BUSINESS CONTACTS", SortOrder = 60 });
        db.Contacts.Add(new Contact { Category = "Water", Name = "Water operator" });
        await db.SaveChangesAsync();

        var ct = CancellationToken.None;
        var catalog = new AdminContactCategoriesController(db);
        var created = await catalog.Create(new CreateContactCategoryRequest { Name = " Local   Shops " }, ct);
        var category = Assert.IsType<ContactCategoryDto>(Assert.IsType<CreatedResult>(created.Result).Value);
        Assert.Equal("Local Shops", category.Name);
        Assert.StartsWith("custom-", category.Code);
        var duplicate = await catalog.Create(new CreateContactCategoryRequest { Name = "local shops" }, ct);
        Assert.IsType<ConflictObjectResult>(duplicate.Result);

        var admin = new AdminContactsController(db);
        var invalid = await admin.Create(new SaveContactRequest { Category = "not-registered", Name = "Example" }, ct);
        Assert.IsType<BadRequestObjectResult>(invalid.Result);
        var contact = await admin.Create(new SaveContactRequest
        {
            Category = category.Code,
            Name = "Example Shop",
            PhoneNumber = "0300 0000000"
        }, ct);
        var contactDto = Assert.IsType<ContactDto>(Assert.IsType<CreatedResult>(contact.Result).Value);

        var publicApi = new ContactsController(db);
        var categories = await publicApi.GetCategories(ct);
        var list = Assert.IsType<List<ContactCategoryDto>>(Assert.IsType<OkObjectResult>(categories.Result).Value);
        Assert.Equal(new[] { "Water", "BusinessContacts", category.Code }, list.Select(x => x.Code));
        var business = await publicApi.GetContacts(category.Code, ct);
        var contacts = Assert.IsType<List<ContactDto>>(Assert.IsType<OkObjectResult>(business.Result).Value);
        Assert.Equal(contactDto, Assert.Single(contacts));
        var water = await publicApi.GetContacts("Water", ct);
        Assert.Equal("Water operator", Assert.Single(
            Assert.IsType<List<ContactDto>>(Assert.IsType<OkObjectResult>(water.Result).Value)).Name);
    }

    [Fact]
    public void Sql_server_can_generate_the_additive_migration_and_the_snapshot_matches()
    {
        using var db = new ApplicationDbContext(new DbContextOptionsBuilder<ApplicationDbContext>()
            .UseSqlServer("Server=localhost;Database=NotUsed;Integrated Security=true;TrustServerCertificate=true")
            .Options);
        Assert.False(db.Database.HasPendingModelChanges());
        var script = db.GetService<IMigrator>().GenerateScript(
            "20261203152945_WaterSupplySocieties", "20261210221500_AddContactCategories");
        Assert.Contains("CREATE TABLE [ContactCategories]", script);
        Assert.Contains("N'Business Contacts'", script);
        Assert.DoesNotContain("UPDATE [Contacts]", script);
        Assert.DoesNotContain("DELETE FROM [Contacts]", script);
        Assert.Equal("Admin", Assert.Single(typeof(AdminContactCategoriesController)
            .GetCustomAttributes(typeof(AuthorizeAttribute), false).Cast<AuthorizeAttribute>()).Roles);
    }
}
