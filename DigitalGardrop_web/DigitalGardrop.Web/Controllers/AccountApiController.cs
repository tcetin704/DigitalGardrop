using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;

namespace DigitalGardrop.Web.Controllers
{
    // 6. HAFTA (MOBIL): JSON hesap API'si.
    // Mobil uygulama giris, kayit ve cikisi HTML formlari yerine bu uc
    // noktalarla yapar. Oturum yine ASP.NET Core Identity cerezidir
    // (DigitalGardrop.Identity); kurallar MVC AccountController ile aynidir.
    // Giris yapilmamissa Identity cerez ayari /api istekleri icin 401 doner.
    [ApiController]
    [Route("api/account")]
    [Authorize]
    public class AccountApiController : ControllerBase
    {
        private readonly ApplicationDbContext _context;
        private readonly UserManager<AppUser> _userManager;
        private readonly SignInManager<AppUser> _signInManager;
        private readonly RoleManager<IdentityRole<int>> _roleManager;

        public AccountApiController(
            ApplicationDbContext context,
            UserManager<AppUser> userManager,
            SignInManager<AppUser> signInManager,
            RoleManager<IdentityRole<int>> roleManager)
        {
            _context = context;
            _userManager = userManager;
            _signInManager = signInManager;
            _roleManager = roleManager;
        }

        // POST: /api/account/login
        // Govde: { "email": "...", "password": "..." }
        // 200: hesap bilgisi + oturum cerezi, 400: dogrulama,
        // 401: hatali bilgi, 423: hesap gecici olarak kilitli.
        //
        // Giris henuz oturum olmadigi icin antiforgery istemez. Yalnizca
        // application/json kabul edilir; baska bir siteden gonderilen HTML
        // formu bu icerik turunu kullanamaz (CORS acik degil).
        [HttpPost("login")]
        [AllowAnonymous]
        [IgnoreAntiforgeryToken]
        [Consumes("application/json")]
        public async Task<IActionResult> Login(
            [FromBody] LoginViewModel model)
        {
            string email = model.Email.Trim().ToLowerInvariant();

            var user = await _userManager.FindByEmailAsync(email);

            if (user == null)
            {
                return Problem(
                    title: "E-posta veya şifre hatalı.",
                    statusCode: StatusCodes.Status401Unauthorized
                );
            }

            var result = await _signInManager.PasswordSignInAsync(
                user,
                model.Password,
                isPersistent: false,
                lockoutOnFailure: true
            );

            if (result.IsLockedOut)
            {
                return Problem(
                    title: "Çok fazla hatalı giriş yaptınız. " +
                           "5 dakika sonra tekrar deneyiniz.",
                    statusCode: StatusCodes.Status423Locked
                );
            }

            if (!result.Succeeded)
            {
                return Problem(
                    title: "E-posta veya şifre hatalı.",
                    statusCode: StatusCodes.Status401Unauthorized
                );
            }

            return Ok(await AccountSummaryAsync(user));
        }

        // POST: /api/account/register
        // Govde: { "displayName", "email", "password", "confirmPassword" }
        // 201: hesap olusturuldu (web sitesindeki gibi otomatik giris
        // yapilmaz), 400: dogrulama veya kayitli e-posta.
        [HttpPost("register")]
        [AllowAnonymous]
        [IgnoreAntiforgeryToken]
        [Consumes("application/json")]
        public async Task<IActionResult> Register(
            [FromBody] RegisterViewModel model)
        {
            string email = model.Email.Trim().ToLowerInvariant();

            if (await _userManager.FindByEmailAsync(email) != null)
            {
                ModelState.AddModelError(
                    nameof(model.Email),
                    "Bu e-posta adresi zaten kayıtlı."
                );

                return ValidationProblem(ModelState);
            }

            if (!await _roleManager.RoleExistsAsync("User"))
            {
                return Problem(
                    title: "Kullanıcı rolü henüz yapılandırılmamış.",
                    statusCode: StatusCodes.Status500InternalServerError
                );
            }

            var user = new AppUser
            {
                DisplayName = model.DisplayName.Trim(),
                Email = email,
                UserName = email,
                Role = "User"
            };

            await using var transaction =
                await _context.Database.BeginTransactionAsync();

            var result = await _userManager.CreateAsync(
                user,
                model.Password
            );

            if (!result.Succeeded)
            {
                AddIdentityErrors(result);
                return ValidationProblem(ModelState);
            }

            var roleResult = await _userManager.AddToRoleAsync(user, "User");

            if (!roleResult.Succeeded)
            {
                AddIdentityErrors(roleResult);
                return ValidationProblem(ModelState);
            }

            await transaction.CommitAsync();

            return StatusCode(
                StatusCodes.Status201Created,
                await AccountSummaryAsync(user)
            );
        }

        // POST: /api/account/logout
        // Sunucu tarafinda oturumu kapatir ve cerezi siler. 204 doner.
        [HttpPost("logout")]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Logout()
        {
            await _signInManager.SignOutAsync();

            return NoContent();
        }

        // GET: /api/account/me
        [HttpGet("me")]
        public async Task<IActionResult> Me()
        {
            var user = await _userManager.GetUserAsync(User);

            if (user == null)
                return Unauthorized();

            return Ok(await AccountSummaryAsync(user));
        }

        // Mobil uygulamanin profil ve yonetici menusu icin kullandigi bilgi.
        private async Task<object> AccountSummaryAsync(AppUser user)
        {
            var roles = await _userManager.GetRolesAsync(user);

            return new
            {
                user.Id,
                user.DisplayName,
                user.Email,
                user.ProfileImageUrl,
                Roles = roles,
                IsAdmin = roles.Contains("Admin")
            };
        }

        // Identity hatalari ilgili alana yazilir (parola kurallari gibi).
        private void AddIdentityErrors(IdentityResult result)
        {
            foreach (var error in result.Errors)
            {
                string field =
                    error.Code.StartsWith("Password", StringComparison.Ordinal)
                        ? nameof(RegisterViewModel.Password)
                        : error.Code.Contains("Email", StringComparison.Ordinal)
                            ? nameof(RegisterViewModel.Email)
                            : string.Empty;

                ModelState.AddModelError(field, error.Description);
            }
        }
    }
}
