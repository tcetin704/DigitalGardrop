using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.ViewModels;
using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers
{
    [Authorize]
    public class ProfileController : Controller
    {
        private readonly ApplicationDbContext _context;
        private readonly IWebHostEnvironment _environment;
        private readonly UserManager<AppUser> _userManager;
        private readonly SignInManager<AppUser> _signInManager;

        public ProfileController(
            ApplicationDbContext context,
            IWebHostEnvironment environment,
            UserManager<AppUser> userManager,
            SignInManager<AppUser> signInManager)
        {
            _context = context;
            _environment = environment;
            _userManager = userManager;
            _signInManager = signInManager;
        }

        // PROFIL GORUNTULEME
        [HttpGet]
        public async Task<IActionResult> Index()
        {
            var user = await _userManager.GetUserAsync(User);

            if (user is null)
                return await SignOutStaleUserAsync();

            int clothingCount = await _context.ClothingItems
                .CountAsync(item => item.UserId == user.Id);

            var roles = await _userManager.GetRolesAsync(user);

            return View(new ProfileSummaryViewModel
            {
                DisplayName = user.DisplayName,
                Email = user.Email ?? "",
                Role = string.Join(", ", roles),
                ProfileImageUrl = user.ProfileImageUrl,
                ClothingCount = clothingCount
            });
        }

        // PROFIL DUZENLEME SAYFASI
        [HttpGet]
        public async Task<IActionResult> Edit()
        {
            var user = await _userManager.GetUserAsync(User);

            if (user is null)
                return await SignOutStaleUserAsync();

            return View(new EditProfileViewModel
            {
                DisplayName = user.DisplayName,
                Email = user.Email ?? "",
                ProfileImageUrl = user.ProfileImageUrl
            });
        }

        // PROFIL GUNCELLEME
        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Edit(
            EditProfileViewModel model)
        {
            var user = await _userManager.GetUserAsync(User);

            if (user is null)
                return await SignOutStaleUserAsync();

            string displayName =
                (model.DisplayName ?? "").Trim();

            string email =
                (model.Email ?? "").Trim().ToLowerInvariant();

            string? imageUrl =
                string.IsNullOrWhiteSpace(model.ProfileImageUrl)
                    ? null
                    : model.ProfileImageUrl.Trim();

            if (displayName.Length < 2 ||
                displayName.Length > 80)
            {
                ModelState.AddModelError(
                    nameof(model.DisplayName),
                    "Kullanıcı adı 2-80 karakter olmalıdır."
                );
            }

            if (model.ProfilePhoto is null &&
                imageUrl is not null &&
                imageUrl != user.ProfileImageUrl &&
                (!Uri.TryCreate(
                    imageUrl,
                    UriKind.Absolute,
                    out var parsedUrl) ||
                 parsedUrl.Scheme != Uri.UriSchemeHttps))
            {
                ModelState.AddModelError(
                    nameof(model.ProfileImageUrl),
                    "Geçerli bir HTTPS görsel adresi giriniz."
                );
            }

            if (!ModelState.IsValid)
                return View(model);

            var existingUser =
                await _userManager.FindByEmailAsync(email);

            if (existingUser != null &&
                existingUser.Id != user.Id)
            {
                ModelState.AddModelError(
                    nameof(model.Email),
                    "Bu e-posta başka bir hesapta kullanılıyor."
                );

                return View(model);
            }

            string? previousImageUrl = user.ProfileImageUrl;
            string? newLocalImageUrl = null;

            // PROFIL FOTOGRAFI YUKLEME
            if (model.ProfilePhoto is not null)
            {
                var uploaded =
                    await LocalImageStorage.SaveAsync(
                        model.ProfilePhoto,
                        _environment,
                        "profile",
                        user.Id,
                        HttpContext.RequestAborted
                    );

                if (!uploaded.IsSuccess)
                {
                    ModelState.AddModelError(
                        nameof(model.ProfilePhoto),
                        uploaded.Error!
                    );

                    return View(model);
                }

                imageUrl = uploaded.Url;
                newLocalImageUrl = uploaded.Url;
            }

            if (user.Email != email)
            {
                user.EmailConfirmed = false;
                user.SecurityStamp = Guid.NewGuid().ToString();
            }

            user.DisplayName = displayName;
            user.Email = email;
            user.UserName = email;
            user.ProfileImageUrl = imageUrl;

            IdentityResult result;

            try
            {
                result = await _userManager.UpdateAsync(user);
            }
            catch (DbUpdateException)
            {
                LocalImageStorage.DeleteIfOwned(
                    newLocalImageUrl,
                    _environment,
                    "profile",
                    user.Id
                );

                ModelState.AddModelError(
                    "",
                    "Profil bilgileri kaydedilemedi."
                );

                return View(model);
            }

            if (!result.Succeeded)
            {
                LocalImageStorage.DeleteIfOwned(
                    newLocalImageUrl,
                    _environment,
                    "profile",
                    user.Id
                );

                foreach (var error in result.Errors)
                {
                    ModelState.AddModelError(
                        "",
                        error.Description
                    );
                }

                return View(model);
            }

            if (previousImageUrl != imageUrl)
            {
                LocalImageStorage.DeleteIfOwned(
                    previousImageUrl,
                    _environment,
                    "profile",
                    user.Id
                );
            }

            // IDENTITY OTURUMUNU YENILE
            await _signInManager.RefreshSignInAsync(user);

            TempData["SuccessMessage"] =
                "Profil bilgileriniz güncellendi.";

            return RedirectToAction(nameof(Index));
        }

        // SIFRE DEGISTIRME SAYFASI
        [HttpGet]
        public IActionResult ChangePassword()
        {
            return View(new ChangePasswordViewModel());
        }

        // IDENTITY ILE SIFRE DEGISTIRME
        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> ChangePassword(
            ChangePasswordViewModel model)
        {
            if (!ModelState.IsValid)
                return View(model);

            var user = await _userManager.GetUserAsync(User);

            if (user is null)
                return await SignOutStaleUserAsync();

            var result =
                await _userManager.ChangePasswordAsync(
                    user,
                    model.CurrentPassword,
                    model.NewPassword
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

            await _signInManager.RefreshSignInAsync(user);

            TempData["SuccessMessage"] =
                "Şifreniz başarıyla değiştirildi.";

            return RedirectToAction(nameof(Index));
        }

        private async Task<IActionResult> SignOutStaleUserAsync()
        {
            await _signInManager.SignOutAsync();

            return RedirectToAction("Login", "Account");
        }
    }
}