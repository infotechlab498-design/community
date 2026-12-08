namespace Community.Api.DTOs.WaterSupply;

public sealed record WaterSupplyBlockDto(
    string Id,
    string Name,
    string SocietyId,
    string Letter);

public sealed record WaterSupplySocietyDto(string Id, string Name);
