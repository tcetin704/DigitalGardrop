using DigitalGardrop.Web.Models;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;

namespace DigitalGardrop.Web.Controllers
{
    // 6. HAFTA (MOBIL): Oturum acmis kullanicinin hesap bilgileri.
    // Mobil uygulama profil ekrani ve yonetici menusu icin kullanir.
    // Giris yapilmamissa Identity cerez ayari /api istekleri icin 401 doner.
    [ApiController]
    [Route("api/account")]
    [Authorize]
    public class AccountApiController : ControllerBase
    {
        private readonly UserManager<AppUser> _userManager;

        public AccountApiController(UserManager<AppUser> userManager)
        {
            _userManager = userManager;
        }

        // GET: /api/account/me
        [HttpGet("me")]
        public async Task<IActionResult> Me()
        {
            var user = await _userManager.GetUserAsync(User);

            if (user == null)
                return Unauthorized();

            var roles = await _userManager.GetRolesAsync(user);

            return Ok(new
            {
                user.Id,
                user.DisplayName,
                user.Email,
                user.ProfileImageUrl,
                Roles = roles,
                IsAdmin = roles.Contains("Admin")
            });
        }
    }
}
