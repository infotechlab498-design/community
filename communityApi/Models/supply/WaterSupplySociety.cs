namespace Community.Api.Models.WaterSupply;

public sealed class WaterSupplySociety
{
    public string Id { get; set; } = "";

    public string Name { get; set; } = "";

    public ICollection<WaterSupplyBlock> Blocks { get; set; }
        = new List<WaterSupplyBlock>();

    public ICollection<WaterSupplySchedule> Schedules { get; set; }
        = new List<WaterSupplySchedule>();
}
