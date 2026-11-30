
using System.ComponentModel.DataAnnotations;
using System.Text.RegularExpressions;

namespace DigitalGardrop.Web.ViewModels
{
    public class ClothingItemApiRequest
    {
        [Required(ErrorMessage = "Kıyafet adı zorunludur.")]
        [StringLength(80, MinimumLength = 3)]
        public string Name { get; set; } = "";

        [Required(ErrorMessage = "Kategori seçiniz.")]
        public int? CategoryId { get; set; }

        [Required(ErrorMessage = "Renk zorunludur.")]
        [StringLength(30)]
        public string Color { get; set; } = "";

        [Required(ErrorMessage = "Mevsim zorunludur.")]
        public string Season { get; set; } = "";

        [Required(ErrorMessage = "Stil zorunludur.")]
        public string Style { get; set; } = "";

        [ClothingImageUrl(
            ErrorMessage = "Geçerli bir görsel adresi giriniz.")]
        public string? ImageUrl { get; set; }
    }

    [AttributeUsage(AttributeTargets.Property)]
    public sealed class ClothingImageUrlAttribute : ValidationAttribute
    {
        private static readonly Regex LocalImagePattern = new(
            @"\A/uploads/clothing/[1-9][0-9]*/[a-zA-Z0-9_-]+\.(?i:jpg|jpeg|png|webp)\z"
        );

        public override bool IsValid(object? value)
        {
            // Fotoğraf eklemek zorunlu değildir.
            if (value is null)
                return true;

            if (value is not string imageUrl)
                return false;

            if (imageUrl.Length == 0)
                return true;

            // Güvensiz karakterleri engelle.
            if (imageUrl.Contains('\\') ||
                imageUrl.Any(c =>
                    char.IsControl(c) || char.IsWhiteSpace(c)))
            {
                return false;
            }

            // Sunucunun ürettiği yerel kıyafet adresleri.
            if (imageUrl.StartsWith("/", StringComparison.Ordinal))
            {
                return LocalImagePattern.IsMatch(imageUrl);
            }

            // Harici HTTP ve HTTPS görsel adresleri.
            if (Uri.TryCreate(
                    imageUrl,
                    UriKind.Absolute,
                    out var uri) &&
                (uri.Scheme == Uri.UriSchemeHttp ||
                 uri.Scheme == Uri.UriSchemeHttps) &&
                !string.IsNullOrEmpty(uri.Host) &&
                string.IsNullOrEmpty(uri.UserInfo) &&
                uri.IsWellFormedOriginalString())
            {
                return true;
            }

            return false;
        }
    }
}
