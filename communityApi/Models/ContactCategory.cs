namespace Community.Api.Models;

public sealed class ContactCategory
{
    public required string Code { get; init; }
    public required string Name { get; init; }
    public required string NormalizedName { get; init; }
    public int SortOrder { get; init; }
}
