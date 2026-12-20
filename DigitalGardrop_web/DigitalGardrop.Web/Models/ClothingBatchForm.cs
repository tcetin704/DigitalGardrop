using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc.ModelBinding.Validation;
using Microsoft.AspNetCore.Mvc.Rendering;

namespace DigitalGardrop.Web.Models;

public sealed class ClothingBatchForm
{
    [ValidateNever]
    public IEnumerable<SelectListItem> Categories { get; set; } = Array.Empty<SelectListItem>();

    [ValidateNever]
    public IFormFile? Photo { get; set; }

    public bool Consent { get; set; }
    public List<ClothingBatchEntry> Items { get; set; } = new() { new(), new() };
}

public sealed class ClothingBatchEntry
{
    [Required, StringLength(80, MinimumLength = 3)]
    public string Name { get; set; } = "";
    [Required]
    public int? CategoryId { get; set; }
    [Required, StringLength(30)]
    public string Color { get; set; } = "";
    [Required, StringLength(30)]
    public string Season { get; set; } = "";
    [Required, StringLength(30)]
    public string Style { get; set; } = "";
    [Required, StringLength(160, MinimumLength = 3)]
    public string Target { get; set; } = "";
}
