namespace DigitalGardrop.Web.Models;

public sealed class Outfit
{
    public int Id { get; set; }
    public int UserId { get; set; }
    public AppUser Owner { get; set; } = null!;
    public string Name { get; set; } = "";
    public string? Description { get; set; }
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public ICollection<OutfitItem> Items { get; set; } = new List<OutfitItem>();
}
