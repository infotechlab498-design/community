namespace Community.Api.Models.WaterSupply;

public sealed class WaterSupplyBlock
{
    /// <summary>Composite id, e.g. OLE-A or LIL-A.</summary>
    public string Id { get; set; } = "";

    public string SocietyId { get; set; } = "";

    public WaterSupplySociety? Society { get; set; }

    /// <summary>Chip letter A–E.</summary>
    public string Letter { get; set; } = "";

    public string Name { get; set; } = "";

    public ICollection<WaterSupplyDayBlock> DayAssignments { get; set; }
        = new List<WaterSupplyDayBlock>();
}
