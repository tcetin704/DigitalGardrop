using System.ComponentModel.DataAnnotations;
using DigitalGardrop.Web.Models;

namespace DigitalGardrop.Web.ViewModels;

public sealed class OutfitWrite
{
    [Required, StringLength(80, MinimumLength = 3)] public string Name { get; set; } = "";
    [StringLength(500)] public string? Description { get; set; }
    [Required, MinLength(2), MaxLength(30)] public List<int> ItemIds { get; set; } = [];
}

public sealed class OutfitDto(int id, string name, string? description, DateTime createdAt, List<StylePiece> items)
{
    public int Id { get; } = id;
    public string Name { get; } = name;
    public string? Description { get; } = description;
    public DateTime CreatedAt { get; } = DateTime.SpecifyKind(createdAt, DateTimeKind.Utc);
    public List<StylePiece> Items { get; } = items;
}

public sealed class TryOnInput
{
    public IFormFile? Photo { get; set; }
    public bool UseSavedProfile { get; set; }
    public int? ClothingItemId { get; set; }
    public int? OutfitId { get; set; }
    public bool Consent { get; set; }
}

public sealed record TryOnDto(Guid Id, int? ClothingItemId, int? OutfitId, string Title,
    string Status, string? ResultImageUrl, string? Error, DateTime CreatedAt, DateTime? FinishedAt);
public sealed record TryOnChoice(int Id, string Name, IReadOnlyList<StylePiece> Items, bool Available, string? UnavailableReason = null);
