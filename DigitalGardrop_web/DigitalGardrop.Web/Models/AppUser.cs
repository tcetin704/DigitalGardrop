using System.ComponentModel.DataAnnotations;
using Microsoft.AspNetCore.Identity;

namespace DigitalGardrop.Web.Models
{
    public class AppUser : IdentityUser<int>
    {
        [Required(ErrorMessage = "Kullanıcı adı zorunludur.")]
        [StringLength(80, MinimumLength = 2)]
        [Display(Name = "Kullanıcı Adı")]
        public string DisplayName { get; set; } = "";

        [Required(ErrorMessage = "E-posta zorunludur.")]
        [EmailAddress(ErrorMessage = "Geçerli bir e-posta giriniz.")]
        [StringLength(254)]
        [Display(Name = "E-posta")]
        public override string? Email { get; set; } = "";

        [StringLength(512)]
        public override string? PasswordHash { get; set; }

        // Eski rollerin Identity sistemine aktarılması için korunuyor.
        [Required]
        [StringLength(20)]
        public string Role { get; set; } = "User";

        [Url(ErrorMessage = "Geçerli bir görsel adresi giriniz.")]
        public string? ProfileImageUrl { get; set; }

        public ICollection<ClothingItem> ClothingItems
            { get; set; } = new List<ClothingItem>();
    }
}