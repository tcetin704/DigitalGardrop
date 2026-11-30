using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;

namespace DigitalGardrop.Web.Controllers
{
    public class AccountController : Controller
    {
        private readonly ApplicationDbContext _context;
        private readonly UserManager<AppUser> _userManager;
        private readonly SignInManager<AppUser> _signInManager;
        private readonly RoleManager<IdentityRole<int>> _roleManager;

        public AccountController(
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

        // KAYIT SAYFASI
        [HttpGet]
        [AllowAnonymous]
        public IActionResult Register()
        {
            return View();
        }

        // KULLANICI KAYDI
        [HttpPost]
        [AllowAnonymous]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Register(
            RegisterViewModel model)
        {
            if (!ModelState.IsValid)
                return View(model);

            string email =
                model.Email.Trim().ToLowerInvariant();

            var existingUser =
                await _userManager.FindByEmailAsync(email);

            if (existingUser != null)
            {
                ModelState.AddModelError(
                    nameof(model.Email),
                    "Bu e-posta adresi zaten kayıtlı."
                );

                return View(model);
            }

            if (!await _roleManager.RoleExistsAsync("User"))
            {
                ModelState.AddModelError(
                    "",
                    "Kullanıcı rolü henüz yapılandırılmamış."
                );

                return View(model);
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
                foreach (var error in result.Errors)
                {
                    ModelState.AddModelError(
                        "",
                        error.Description
                    );
                }

                return View(model);
            }

            var roleResult =
                await _userManager.AddToRoleAsync(user, "User");

            if (!roleResult.Succeeded)
            {
                foreach (var error in roleResult.Errors)
                {
                    ModelState.AddModelError(
                        "",
                        error.Description
                    );
                }

                return View(model);
            }

            await transaction.CommitAsync();

            TempData["SuccessMessage"] =
                "Kayıt başarılı! Artık giriş yapabilirsiniz.";

            return RedirectToAction(nameof(Login));
        }

        // GIRIS SAYFASI
        [HttpGet]
        [AllowAnonymous]
        public IActionResult Login()
        {
            return View();
        }

        // KULLANICI GIRISI
        [HttpPost]
        [AllowAnonymous]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Login(
            LoginViewModel model)
        {
            if (!ModelState.IsValid)
                return View(model);

            string email =
                model.Email.Trim().ToLowerInvariant();

            var user =
                await _userManager.FindByEmailAsync(email);

            if (user == null)
            {
                ModelState.AddModelError(
                    "",
                    "E-posta veya şifre hatalı."
                );

                return View(model);
            }

            var result =
                await _signInManager.PasswordSignInAsync(
                    user,
                    model.Password,
                    isPersistent: false,
                    lockoutOnFailure: true
                );

            if (result.Succeeded)
            {
                TempData["SuccessMessage"] =
                    "Başarıyla giriş yaptınız.";

                return RedirectToAction("Index", "Home");
            }

            if (result.IsLockedOut)
            {
                ModelState.AddModelError(
                    "",
                    "Çok fazla hatalı giriş yaptınız. " +
                    "5 dakika sonra tekrar deneyiniz."
                );

                return View(model);
            }

            ModelState.AddModelError(
                "",
                "E-posta veya şifre hatalı."
            );

            return View(model);
        }

        // OTURUMU KAPAT
        [HttpPost]
        [Authorize]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Logout()
        {
            await _signInManager.SignOutAsync();

            return RedirectToAction(nameof(Login));
        }

        // YETKISIZ ERISIM
        [HttpGet]
        [AllowAnonymous]
        public IActionResult AccessDenied()
        {
            return StatusCode(
                403,
                "Bu sayfaya erişim yetkiniz bulunmamaktadır."
            );
        }
    }
}