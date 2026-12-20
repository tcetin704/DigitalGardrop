
using System.Security.Claims;
using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Hosting;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.Mvc.Rendering;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers
{
    // Gardiroba yalnizca giris yapmis kisiler erisebilir.
    [Authorize]
    public class ClothingItemsController : Controller
    {
        private readonly ApplicationDbContext _context;
        private readonly IWebHostEnvironment _environment;
        private readonly ClothingPhotoAiProcessor _clothingPhotoAi;

        public ClothingItemsController(ApplicationDbContext context,
            IWebHostEnvironment environment, ClothingPhotoAiProcessor clothingPhotoAi)
        {
            _context = context;
            _environment = environment;
            _clothingPhotoAi = clothingPhotoAi;
        }

        // Giris yapan kullanicinin Id bilgisini al.
        private int? GetCurrentUserId()
        {
            string? value = User.FindFirst(
                ClaimTypes.NameIdentifier
            )?.Value;

            return int.TryParse(value, out int userId)
                ? userId
                : null;
        }

        // Normal kullanici sadece kendi kiyafetlerine erisir.
        // Admin tum kiyafetleri gorebilir.
        private IQueryable<ClothingItem> AccessibleItems(
            int userId)
        {
            IQueryable<ClothingItem> query =
                _context.ClothingItems;

            if (!User.IsInRole("Admin"))
            {
                query = query.Where(
                    item => item.UserId == userId
                );
            }

            return query;
        }

        // Kategori secim listesini doldur.
        private async Task FillCategoriesAsync(
            ClothingItemFormViewModel model)
        {
            var categories = await _context.Categories
                .AsNoTracking()
                .OrderBy(c => c.Name)
                .ToListAsync();

            model.Categories = new SelectList(
                categories,
                "Id",
                "Name",
                model.CategoryId
            );
        }

        // GET: /ClothingItems?search=...&category=...&season=...&color=...&sort=...
        [HttpGet]
        public async Task<IActionResult> Index(
            [FromQuery] string? search,
            [FromQuery] string? category,
            [FromQuery] string? season,
            [FromQuery] string? color,
            [FromQuery] string? style,
            [FromQuery] string? sort)
        {
            int? userId = GetCurrentUserId();

            if (!userId.HasValue)
                return Forbid();

            // Filtre secenekleri yalnizca kullanicinin gorme yetkisi olan veriden gelir.
            var accessible = AccessibleItems(userId.Value).AsNoTracking();
            var facets = await accessible
                .Select(x => new { x.Category, x.Season, x.Color, x.Style })
                .ToListAsync();

            var query = accessible;
            string cleanSearch = (search ?? "").Trim();
            if (cleanSearch.Length > 80) cleanSearch = cleanSearch[..80];
            string cleanCategory = (category ?? "").Trim();
            string cleanSeason = (season ?? "").Trim();
            string cleanColor = (color ?? "").Trim();
            string cleanStyle = (style ?? "").Trim();
            string cleanSort = sort switch
            {
                "oldest" => "oldest",
                "name" => "name",
                "category" => "category",
                _ => "newest"
            };

            if (!string.IsNullOrWhiteSpace(cleanSearch))
            {
                var keyword = cleanSearch.ToLowerInvariant();
                query = query.Where(x =>
                    x.Name.ToLower().Contains(keyword) ||
                    x.Category.ToLower().Contains(keyword) ||
                    x.Color.ToLower().Contains(keyword) ||
                    x.Season.ToLower().Contains(keyword) ||
                    x.Style.ToLower().Contains(keyword));
            }
            if (!string.IsNullOrWhiteSpace(cleanCategory))
                query = query.Where(x => x.Category == cleanCategory);
            if (!string.IsNullOrWhiteSpace(cleanSeason))
                query = query.Where(x => x.Season == cleanSeason);
            if (!string.IsNullOrWhiteSpace(cleanColor))
                query = query.Where(x => x.Color == cleanColor);

            if (!string.IsNullOrWhiteSpace(cleanStyle))
                query = query.Where(x => x.Style == cleanStyle);

            query = cleanSort switch
            {
                "oldest" => query.OrderBy(x => x.Id),
                "name" => query.OrderBy(x => x.Name).ThenBy(x => x.Id),
                "category" => query.OrderBy(x => x.Category).ThenBy(x => x.Name),
                _ => query.OrderByDescending(x => x.Id)
            };

            var model = new DigitalGardrop.Web.ViewModels.WardrobeIndexViewModel
            {
                Items = await query.ToListAsync(),
                TotalCount = facets.Count,
                Search = cleanSearch,
                Category = cleanCategory,
                Season = cleanSeason,
                Color = cleanColor,
                Style = cleanStyle,
                Sort = cleanSort,
                Categories = facets.Select(x => x.Category).Where(x => !string.IsNullOrWhiteSpace(x))
                    .Distinct(StringComparer.OrdinalIgnoreCase).OrderBy(x => x).ToList(),
                Seasons = facets.Select(x => x.Season).Where(x => !string.IsNullOrWhiteSpace(x))
                    .Distinct(StringComparer.OrdinalIgnoreCase).OrderBy(x => x).ToList(),
                Styles = facets.Select(x => x.Style)
                    .Where(x => !string.IsNullOrWhiteSpace(x))
                    .Distinct(StringComparer.OrdinalIgnoreCase)
                    .OrderBy(x => x).ToList(),
                Colors = facets.Select(x => x.Color).Where(x => !string.IsNullOrWhiteSpace(x))
                    .Distinct(StringComparer.OrdinalIgnoreCase).OrderBy(x => x).ToList()
            };

            return View(model);
        }

        // GET: /ClothingItems/Create
        [HttpGet]
        public async Task<IActionResult> Create()
        {
            if (!GetCurrentUserId().HasValue)
                return Forbid();

            var model = new ClothingItemFormViewModel();

            await FillCategoriesAsync(model);

            return View(model);
        }

        // POST: /ClothingItems/Create
        [HttpPost]
        [ValidateAntiForgeryToken]
        [Microsoft.AspNetCore.RateLimiting.EnableRateLimiting("tryon")]
        [RequestSizeLimit(6 * 1024 * 1024)]
        public async Task<IActionResult> Create(
            ClothingItemFormViewModel model)
        {
            int? userId = GetCurrentUserId();

            if (!userId.HasValue)
                return Forbid();

            if (model.UploadMode is not ("garment" or "worn" or "internet"))
                ModelState.AddModelError("", "Geçerli bir ekleme yöntemi seç.");
            if ((model.UploadMode is "worn" or "internet") && model.ImageFile is null)
                ModelState.AddModelError(nameof(model.ImageFile), "Bir fotoğraf seç.");
            if (model.UploadMode == "worn")
            {
                if (string.IsNullOrWhiteSpace(model.ExtractionTarget))
                    ModelState.AddModelError(nameof(model.ExtractionTarget), "Fotoğraftan ayrılacak kıyafeti tarif et.");
                if (!model.AiNormalizeImage)
                    ModelState.AddModelError(nameof(model.AiNormalizeImage), "Üzerindeki kıyafeti ayırmak için AI onayı gerekli.");
            }
            if (!ModelState.IsValid)
            {
                await FillCategoriesAsync(model);
                return View(model);
            }

            var category = await _context.Categories
                .AsNoTracking()
                .FirstOrDefaultAsync(
                    c => c.Id == model.CategoryId
                );

            if (category == null)
            {
                ModelState.AddModelError(
                    nameof(model.CategoryId),
                    "Geçerli bir kategori seçiniz."
                );

                await FillCategoriesAsync(model);

                return View(model);
            }

            string? newImageUrl = null;
            if (model.ImageFile is not null)
            {
                var uploaded = await LocalImageStorage.SaveAsync(
                    model.ImageFile, _environment, "clothing", userId.Value,
                    HttpContext.RequestAborted,
                    model.AiNormalizeImage ? (image, ct) => _clothingPhotoAi.ProcessAsync(image,
                        model.UploadMode == "worn" ? model.ExtractionTarget : model.Name, ct) : null);
                if (!uploaded.IsSuccess)
                {
                    ModelState.AddModelError(nameof(model.ImageFile), uploaded.Error!);
                    await FillCategoriesAsync(model);
                    return View(model);
                }
                newImageUrl = uploaded.Url;
            }

            var item = new ClothingItem
            {
                Name = model.Name,
                CategoryId = category.Id,
                Category = category.Name,
                Color = model.Color,
                Season = model.Season,
                Style = model.Style,

                ImageUrl = newImageUrl,

                // Kiyafetin sahibini sunucu belirler.
                UserId = userId.Value
            };

            _context.ClothingItems.Add(item);
            try
            {
                await _context.SaveChangesAsync();
            }
            catch
            {
                LocalImageStorage.DeleteIfOwned(newImageUrl, _environment, "clothing", userId.Value);
                throw;
            }

            TempData["SuccessMessage"] =
                $"{item.Name} gardırobuna başarıyla eklendi.";

            return RedirectToAction(nameof(Index));
        }

        [HttpGet]
        public async Task<IActionResult> CreateBatch()
        {
            if (!GetCurrentUserId().HasValue) return Forbid();
            var model = new ClothingBatchForm();
            await FillBatchCategories(model);
            return View(model);
        }

        private async Task FillBatchCategories(ClothingBatchForm model)
        {
            model.Categories = new SelectList(await _context.Categories.AsNoTracking()
                .OrderBy(c => c.Name).ToListAsync(), "Id", "Name");
        }

        [HttpPost, ValidateAntiForgeryToken]
        [Microsoft.AspNetCore.RateLimiting.EnableRateLimiting("tryon")]
        [RequestSizeLimit(6 * 1024 * 1024)]
        public async Task<IActionResult> CreateBatch(ClothingBatchForm model, CancellationToken ct)
        {
            var owner = GetCurrentUserId();
            if (!owner.HasValue) return Forbid();
            if (model.Items.Count is < 2 or > 4)
                ModelState.AddModelError("", "Bir fotoğraftan 2–4 kıyafet seç.");
            if (model.Photo is null || model.Photo.Length is <= 0 or > LocalImageStorage.MaxFileSizeBytes)
                ModelState.AddModelError(nameof(model.Photo), "En fazla 5 MB boyutunda bir fotoğraf seç.");
            if (!model.Consent)
                ModelState.AddModelError(nameof(model.Consent), "AI görsel işleme onayı gerekli.");
            if (!_clothingPhotoAi.Configured)
                ModelState.AddModelError("", "AI servisi henüz yapılandırılmamış.");

            var categories = await _context.Categories.AsNoTracking().ToDictionaryAsync(c => c.Id, ct);
            if (model.Items.Any(x => !x.CategoryId.HasValue || !categories.ContainsKey(x.CategoryId.Value)))
                ModelState.AddModelError("", "Her kıyafet için geçerli bir kategori seç.");
            if (model.Items.Select(x => x.Target?.Trim()).Distinct(StringComparer.OrdinalIgnoreCase).Count() != model.Items.Count)
                ModelState.AddModelError("", "Her kıyafeti ayırt edici ve farklı bir tarifle belirt.");
            if (!ModelState.IsValid)
            {
                await FillBatchCategories(model);
                return View(model);
            }

            var created = new List<ClothingItem>();
            var saved = new List<string>();
            bool committed = false;
            try
            {
                foreach (var entry in model.Items)
                {
                    var result = await LocalImageStorage.SaveAsync(model.Photo!, _environment, "clothing", owner.Value, ct,
                        (image, cancel) => _clothingPhotoAi.ProcessAsync(image, entry.Target, cancel));
                    if (!result.IsSuccess)
                    {
                        ModelState.AddModelError("", $"{entry.Name}: {result.Error}");
                        await FillBatchCategories(model);
                        return View(model);
                    }
                    saved.Add(result.Url!);
                    var category = categories[entry.CategoryId!.Value];
                    created.Add(new ClothingItem
                    {
                        UserId = owner.Value, Name = entry.Name.Trim(), CategoryId = category.Id,
                        Category = category.Name, Color = entry.Color.Trim(), Season = entry.Season,
                        Style = entry.Style, ImageUrl = result.Url
                    });
                }
                _context.ClothingItems.AddRange(created);
                await _context.SaveChangesAsync(ct);
                committed = true;
                TempData["SuccessMessage"] = $"{created.Count} ayrı kıyafet gardırobuna eklendi.";
                return RedirectToAction(nameof(Index));
            }
            finally
            {
                if (!committed)
                    foreach (var url in saved)
                        LocalImageStorage.DeleteIfOwned(url, _environment, "clothing", owner.Value);
            }
        }

        // GET: /ClothingItems/Details/5
        [HttpGet]
        public async Task<IActionResult> Details(int id)
        {
            int? userId = GetCurrentUserId();

            if (!userId.HasValue)
                return Forbid();

            var item = await AccessibleItems(userId.Value)
                .AsNoTracking()
                .FirstOrDefaultAsync(x => x.Id == id);

            if (item == null)
                return NotFound();

            return View(item);
        }

        // GET: /ClothingItems/Edit/5
        [HttpGet]
        public async Task<IActionResult> Edit(int id)
        {
            int? userId = GetCurrentUserId();

            if (!userId.HasValue)
                return Forbid();

            var item = await AccessibleItems(userId.Value)
                .AsNoTracking()
                .FirstOrDefaultAsync(x => x.Id == id);

            if (item == null)
                return NotFound();

            int? categoryId = item.CategoryId;

            if (categoryId == null)
            {
                categoryId = await _context.Categories
                    .Where(c => c.Name == item.Category)
                    .Select(c => (int?)c.Id)
                    .FirstOrDefaultAsync();
            }

            var model = new ClothingItemFormViewModel
            {
                Id = item.Id,
                Name = item.Name,
                CategoryId = categoryId,
                Color = item.Color,
                Season = item.Season,
                Style = item.Style,
                ExistingImageUrl = item.ImageUrl
            };

            await FillCategoriesAsync(model);

            return View(model);
        }

        // POST: /ClothingItems/Edit/5
        [HttpPost]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Edit(
            int id,
            ClothingItemFormViewModel model)
        {
            int? userId = GetCurrentUserId();

            if (!userId.HasValue)
                return Forbid();

            // Sadece erisim yetkisi olan kiyafeti bul.
            var item = await AccessibleItems(userId.Value)
                .FirstOrDefaultAsync(x => x.Id == id);

            if (item == null)
                return NotFound();

            model.Id = id;
            model.ExistingImageUrl = item.ImageUrl;

            if (!ModelState.IsValid)
            {
                await FillCategoriesAsync(model);
                return View(model);
            }

            var category = await _context.Categories
                .AsNoTracking()
                .FirstOrDefaultAsync(
                    c => c.Id == model.CategoryId
                );

            if (category == null)
            {
                ModelState.AddModelError(
                    nameof(model.CategoryId),
                    "Geçerli bir kategori seçiniz."
                );

                await FillCategoriesAsync(model);

                return View(model);
            }

            string? previousImageUrl = item.ImageUrl;
            string? newLocalImageUrl = null;
            int imageOwnerId = item.UserId ?? userId.Value;

            if (model.ImageFile is not null)
            {
                var uploaded = await LocalImageStorage.SaveAsync(
                    model.ImageFile, _environment, "clothing", imageOwnerId,
                    HttpContext.RequestAborted);
                if (!uploaded.IsSuccess)
                {
                    ModelState.AddModelError(nameof(model.ImageFile), uploaded.Error!);
                    await FillCategoriesAsync(model);
                    return View(model);
                }
                newLocalImageUrl = uploaded.Url;
                item.ImageUrl = uploaded.Url;
            }
            else if (model.RemoveImage)
            {
                item.ImageUrl = null;
            }

            item.Name = model.Name;
            item.CategoryId = category.Id;
            item.Category = category.Name;
            item.Color = model.Color;
            item.Season = model.Season;
            item.Style = model.Style;

            // UserId degistirilmez.
            try
            {
                await _context.SaveChangesAsync();
            }
            catch
            {
                LocalImageStorage.DeleteIfOwned(newLocalImageUrl, _environment, "clothing", imageOwnerId);
                throw;
            }

            if (previousImageUrl != item.ImageUrl)
                LocalImageStorage.DeleteIfOwned(previousImageUrl, _environment, "clothing", imageOwnerId);

            TempData["SuccessMessage"] =
                $"{item.Name} başarıyla güncellendi.";

            return RedirectToAction(nameof(Index));
        }

        // GET: /ClothingItems/Delete/5
        [HttpGet]
        public async Task<IActionResult> Delete(int id)
        {
            int? userId = GetCurrentUserId();

            if (!userId.HasValue)
                return Forbid();

            var item = await AccessibleItems(userId.Value)
                .AsNoTracking()
                .FirstOrDefaultAsync(x => x.Id == id);

            if (item == null)
                return NotFound();

            return View(item);
        }

        // POST: /ClothingItems/Delete/5
        [HttpPost]
        [ActionName("Delete")]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> DeleteConfirmed(
            int id)
        {
            int? userId = GetCurrentUserId();

            if (!userId.HasValue)
                return Forbid();

            var item = await AccessibleItems(userId.Value)
                .FirstOrDefaultAsync(x => x.Id == id);

            if (item == null)
                return NotFound();

            string name = item.Name;
            string? imageUrl = item.ImageUrl;
            int imageOwnerId = item.UserId ?? userId.Value;

            _context.ClothingItems.Remove(item);
            await _context.SaveChangesAsync();
            LocalImageStorage.DeleteIfOwned(imageUrl, _environment, "clothing", imageOwnerId);

            TempData["SuccessMessage"] =
                $"{name} gardırobundan silindi.";

            return RedirectToAction(nameof(Index));
        }
    }
}
