using System.ComponentModel.DataAnnotations;
using Community.Api.Models;

namespace Community.Api.DTOs;

public sealed record ContactCategoryDto(string Code, string Name)
{
    public static ContactCategoryDto From(ContactCategory category) =>
        new(category.Code, category.Name);
}

public sealed class CreateContactCategoryRequest
{
    [Required]
    [StringLength(50)]
    public string Name { get; init; } = "";
}
