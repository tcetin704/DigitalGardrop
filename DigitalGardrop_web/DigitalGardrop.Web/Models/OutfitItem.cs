namespace DigitalGardrop.Web.Models;

public sealed class OutfitItem
{
    public int OutfitId { get; set; }
    public Outfit Outfit { get; set; } = null!;
    public int ClothingItemId { get; set; }
    public ClothingItem ClothingItem { get; set; } = null!;
    public int Position { get; set; }
}
