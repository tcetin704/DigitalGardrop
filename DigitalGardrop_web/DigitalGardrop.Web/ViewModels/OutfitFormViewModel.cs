using System.ComponentModel.DataAnnotations;
using DigitalGardrop.Web.Models;
using Microsoft.AspNetCore.Mvc.ModelBinding;
using Microsoft.AspNetCore.Mvc.ModelBinding.Validation;

namespace DigitalGardrop.Web.ViewModels;

public sealed class OutfitFormViewModel
{
    [BindNever]
    public int Id { get; set; }

    [Display(Name = "Kombin adı")]
    [Required(ErrorMessage = "Kombin adı zorunludur.")]
    [StringLength(80, MinimumLength = 3, ErrorMessage = "Kombin adı 3–80 karakter olmalıdır.")]
    public string Name { get; set; } = "";

    [Display(Name = "Açıklama")]
    [StringLength(500, ErrorMessage = "Açıklama en fazla 500 karakter olabilir.")]
    public string? Description { get; set; }

    public List<int> SelectedIds { get; set; } = new();

    [BindNever, ValidateNever]
    public List<ClothingItem> Choices { get; set; } = new();
}
