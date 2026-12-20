namespace DigitalGardrop.Web.Models;

public enum TryOnState { Pending, Processing, Succeeded, Failed }

// Yalnız sonuç saklanır. Kaynak kişi fotoğrafı bu modele hiç girmez.
public sealed class TryOnResult
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public int UserId { get; set; }
    public int? ClothingItemId { get; set; }
    public int? OutfitId { get; set; }
    public string Title { get; set; } = "";
    public TryOnState Status { get; set; } = TryOnState.Pending;
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime? FinishedAt { get; set; }
    public string? Error { get; set; }
    public string? ResultImageUrl { get; set; }
    public byte[]? ResultImage { get; set; }
}
