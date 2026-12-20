
using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Mvc.ModelBinding.Validation;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.AspNetCore.Http;

namespace DigitalGardrop.Web.Models
{
    public class ClothingItemFormViewModel
    {
        public int Id { get; set; }

        [Required(ErrorMessage = "Kıyafet adı zorunludur.")]
        [StringLength(80, MinimumLength = 3,
            ErrorMessage = "Kıyafet adı 3-80 karakter olmalıdır.")]
        [Display(Name = "Kıyafet Adı")]
        public string Name { get; set; } = "";

        [Required(ErrorMessage = "Kategori seçiniz.")]
        [Display(Name = "Kategori")]
        public int? CategoryId { get; set; }

        [Required(ErrorMessage = "Renk zorunludur.")]
        [StringLength(30)]
        [Display(Name = "Renk")]
        public string Color { get; set; } = "";

        [Required(ErrorMessage = "Mevsim seçiniz.")]
        [Display(Name = "Mevsim")]
        public string Season { get; set; } = "";

        [Required(ErrorMessage = "Stil seçiniz.")]
        [Display(Name = "Stil")]
        public string Style { get; set; } = "";

        [Display(Name = "Kıyafet Fotoğrafı")]
        [ValidateNever]
        public IFormFile? ImageFile { get; set; }

        public string UploadMode { get; set; } = "garment";

        [StringLength(160)]
        public string? ExtractionTarget { get; set; }

        [Display(Name = "AI ile katalog görseli oluştur")]
        public bool AiNormalizeImage { get; set; }

        [ValidateNever]
        public string? ExistingImageUrl { get; set; }

        [Display(Name = "Mevcut fotoğrafı kaldır")]
        public bool RemoveImage { get; set; }

        [ValidateNever]
        public IEnumerable<SelectListItem> Categories
            { get; set; } = new List<SelectListItem>();
    }
}
