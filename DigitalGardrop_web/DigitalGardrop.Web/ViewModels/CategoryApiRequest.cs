using System.ComponentModel.DataAnnotations;

namespace DigitalGardrop.Web.ViewModels
{
    // 6. HAFTA (MOBIL): Kategori ekleme/duzenleme istegi.
    // Kurallar ClothingCategory modeliyle aynidir.
    public class CategoryApiRequest
    {
        [Required(ErrorMessage = "Kategori adı zorunludur.")]
        [StringLength(50, MinimumLength = 2,
            ErrorMessage = "Kategori adı 2-50 karakter olmalıdır.")]
        public string Name { get; set; } = "";
    }
}
