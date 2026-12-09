using System.Security.Claims;
using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers;

[Authorize]
public sealed class OutfitsController(ApplicationDbContext db) : Controller
{
    private int? CurrentUserId => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier),
        out var id) && id > 0 ? id : null;

    // Kombinler kişiseldir; Admin de bu ekranlarda yalnızca kendi kombinlerini yönetir.
    private IQueryable<Outfit> OwnedOutfits(int id) => db.Outfits.Where(x => x.UserId == id);
    private IQueryable<ClothingItem> OwnedClothes(int id) => db.ClothingItems.Where(x => x.UserId == id);
    private IQueryable<Outfit> WithPieces(int userId) => OwnedOutfits(userId)
        .Include(x => x.Items).ThenInclude(x => x.ClothingItem);

    private async Task FillChoices(OutfitFormViewModel model, int userId)
    {
        model.Choices = await OwnedClothes(userId).AsNoTracking()
            .OrderBy(x => x.Category).ThenBy(x => x.Name).ThenBy(x => x.Id).ToListAsync();
    }

    private async Task<bool> ValidateSelection(OutfitFormViewModel model, int userId)
    {
        model.Name = (model.Name ?? "").Trim();
        model.SelectedIds ??= new();
        if (model.Name.Length < 3)
            ModelState.AddModelError(nameof(model.Name), "Kombin adı en az 3 karakter olmalıdır.");
        if (model.SelectedIds.Count < 2 || model.SelectedIds.Count > 30)
            ModelState.AddModelError(nameof(model.SelectedIds), "En az 2, en fazla 30 kıyafet seçiniz.");
        if (model.SelectedIds.Distinct().Count() != model.SelectedIds.Count)
            ModelState.AddModelError(nameof(model.SelectedIds), "Aynı kıyafet birden fazla seçilemez.");
        if (!ModelState.IsValid) return false;

        var count = await OwnedClothes(userId)
            .CountAsync(x => model.SelectedIds.Contains(x.Id));
        if (count != model.SelectedIds.Count)
            ModelState.AddModelError(nameof(model.SelectedIds), "Seçilen kıyafetlerden biri silinmiş veya size ait değil.");
        return ModelState.IsValid;
    }

    [HttpGet]
    public async Task<IActionResult> Index()
    {
        if (CurrentUserId is not int userId) return Forbid();
        var outfits = await WithPieces(userId).AsNoTracking()
            .OrderByDescending(x => x.CreatedAt).ThenByDescending(x => x.Id).ToListAsync();
        return View(outfits);
    }

    [HttpGet]
    public async Task<IActionResult> Details(int id)
    {
        if (CurrentUserId is not int userId) return Forbid();
        var outfit = await WithPieces(userId).AsNoTracking().FirstOrDefaultAsync(x => x.Id == id);
        if (outfit is null) return NotFound();
        return View(outfit);
    }

    [HttpGet]
    public async Task<IActionResult> Create()
    {
        if (CurrentUserId is not int userId) return Forbid();
        var model = new OutfitFormViewModel();
        await FillChoices(model, userId);
        return View(model);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(OutfitFormViewModel model)
    {
        if (CurrentUserId is not int userId) return Forbid();
        if (!await ValidateSelection(model, userId))
        {
            await FillChoices(model, userId);
            return View(model);
        }
        var outfit = new Outfit
        {
            UserId = userId, Name = model.Name,
            Description = string.IsNullOrWhiteSpace(model.Description) ? null : model.Description.Trim()
        };
        for (int i = 0; i < model.SelectedIds.Count; i++)
            outfit.Items.Add(new OutfitItem { ClothingItemId = model.SelectedIds[i], Position = i });
        db.Outfits.Add(outfit);
        try { await db.SaveChangesAsync(); }
        catch (DbUpdateException)
        {
            ModelState.AddModelError("", "Kombin kaydedilemedi. Kıyafetleri kontrol edip tekrar deneyiniz.");
            await FillChoices(model, userId);
            return View(model);
        }
        TempData["SuccessMessage"] = "Kombin başarıyla oluşturuldu.";
        return RedirectToAction(nameof(Details), new { id = outfit.Id });
    }

    [HttpGet]
    public async Task<IActionResult> Edit(int id)
    {
        if (CurrentUserId is not int userId) return Forbid();
        var outfit = await WithPieces(userId).AsNoTracking().FirstOrDefaultAsync(x => x.Id == id);
        if (outfit is null) return NotFound();
        var model = new OutfitFormViewModel
        {
            Id = outfit.Id, Name = outfit.Name, Description = outfit.Description,
            SelectedIds = outfit.Items.OrderBy(x => x.Position).Select(x => x.ClothingItemId).ToList()
        };
        await FillChoices(model, userId);
        return View(model);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Edit(int id, OutfitFormViewModel model)
    {
        if (CurrentUserId is not int userId) return Forbid();
        var outfit = await OwnedOutfits(userId).Include(x => x.Items).FirstOrDefaultAsync(x => x.Id == id);
        if (outfit is null) return NotFound();
        model.Id = id;
        if (!await ValidateSelection(model, userId))
        {
            await FillChoices(model, userId);
            return View(model);
        }
        outfit.Name = model.Name;
        outfit.Description = string.IsNullOrWhiteSpace(model.Description) ? null : model.Description.Trim();
        var wanted = model.SelectedIds.ToHashSet();
        foreach (var old in outfit.Items.Where(x => !wanted.Contains(x.ClothingItemId)).ToList())
            db.OutfitItems.Remove(old);
        // Mevcut baglantilari koruyarak bilesik anahtar cakismasini onle.
        for (int i = 0; i < model.SelectedIds.Count; i++)
        {
            int clothingId = model.SelectedIds[i];
            var existing = outfit.Items.FirstOrDefault(x => x.ClothingItemId == clothingId);
            if (existing is not null) existing.Position = i;
            else outfit.Items.Add(new OutfitItem { OutfitId = id, ClothingItemId = clothingId, Position = i });
        }
        try { await db.SaveChangesAsync(); }
        catch (DbUpdateException)
        {
            ModelState.AddModelError("", "Kombin güncellenemedi. Kıyafetleri kontrol edip tekrar deneyiniz.");
            await FillChoices(model, userId);
            return View(model);
        }
        TempData["SuccessMessage"] = "Kombin başarıyla güncellendi.";
        return RedirectToAction(nameof(Details), new { id });
    }

    [HttpGet]
    public async Task<IActionResult> Delete(int id)
    {
        if (CurrentUserId is not int userId) return Forbid();
        var outfit = await OwnedOutfits(userId).AsNoTracking().FirstOrDefaultAsync(x => x.Id == id);
        if (outfit is null) return NotFound();
        return View(outfit);
    }

    [HttpPost, ActionName("Delete"), ValidateAntiForgeryToken]
    public async Task<IActionResult> DeleteConfirmed(int id)
    {
        if (CurrentUserId is not int userId) return Forbid();
        var outfit = await OwnedOutfits(userId).FirstOrDefaultAsync(x => x.Id == id);
        if (outfit is null) return NotFound();
        db.Outfits.Remove(outfit);
        try { await db.SaveChangesAsync(); }
        catch (DbUpdateException)
        {
            ModelState.AddModelError("", "Kombin silinemedi. Tekrar deneyiniz.");
            return View("Delete", outfit);
        }
        TempData["SuccessMessage"] = "Kombin silindi. Gardırobunuzdaki kıyafetler korunuyor.";
        return RedirectToAction(nameof(Index));
    }
}
