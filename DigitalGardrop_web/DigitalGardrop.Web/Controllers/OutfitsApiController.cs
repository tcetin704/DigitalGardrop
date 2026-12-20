using System.Security.Claims;
using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.Services;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers;

[Authorize, ApiController, Route("api/outfits")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class OutfitsApiController(ApplicationDbContext db, StyleAssistantService wardrobe) : ControllerBase
{
    private int Owner => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 0;
    private IQueryable<Outfit> Mine => db.Outfits.Where(o => o.UserId == Owner);

    private IQueryable<OutfitDto> Read(int? id = null) => Mine.AsNoTracking().Where(o => !id.HasValue || o.Id == id)
        .OrderByDescending(o => o.CreatedAt).ThenByDescending(o => o.Id)
        .Select(o => new OutfitDto(o.Id, o.Name, o.Description, o.CreatedAt,
            o.Items.Where(i => i.ClothingItem.UserId == o.UserId).OrderBy(i => i.Position)
                .Select(i => new StylePiece(i.ClothingItemId, i.ClothingItem.Name,
                    i.ClothingItem.CategoryEntity != null ? i.ClothingItem.CategoryEntity.Name : i.ClothingItem.Category,
                    i.ClothingItem.Color, i.ClothingItem.Season, i.ClothingItem.Style, i.ClothingItem.ImageUrl)).ToList()));

    [HttpGet]
    public async Task<IActionResult> List(CancellationToken ct) => Ok(await Read().ToListAsync(ct));

    [HttpGet("{id:int}")]
    public async Task<IActionResult> Get(int id, CancellationToken ct)
    {
        var outfit = await Read(id).FirstOrDefaultAsync(ct);
        return outfit is null ? NotFound() : Ok(outfit);
    }

    [HttpPost, ValidateAntiForgeryToken]
    public async Task<IActionResult> Create(OutfitWrite input, CancellationToken ct)
    {
        try
        {
            var saved = await wardrobe.SaveOutfitAsync(Owner,
                new StyleSaveOutfitRequest { Name = input.Name, ItemIds = input.ItemIds }, ct, input.Description);
            return CreatedAtAction(nameof(Get), new { id = saved.Id }, await Read(saved.Id).FirstAsync(ct));
        }
        catch (StyleSelectionException ex) { return Invalid(ex.Message); }
    }

    [HttpPut("{id:int}"), ValidateAntiForgeryToken]
    public async Task<IActionResult> Update(int id, OutfitWrite input, CancellationToken ct)
    {
        var outfit = await Mine.Include(o => o.Items).FirstOrDefaultAsync(o => o.Id == id, ct);
        if (outfit is null) return NotFound();
        var ids = input.ItemIds;
        if (input.Name.Trim().Length < 3 || ids.Distinct().Count() != ids.Count ||
            await db.ClothingItems.CountAsync(c => ids.Contains(c.Id) && c.UserId == Owner, ct) != ids.Count)
            return Invalid("Kombin adını ve seçtiğin kıyafetleri kontrol et.");
        outfit.Name = input.Name.Trim();
        outfit.Description = input.Description?.Trim();
        db.OutfitItems.RemoveRange(outfit.Items.Where(i => !ids.Contains(i.ClothingItemId)).ToList());
        for (int pos = 0; pos < ids.Count; pos++)
        {
            var piece = outfit.Items.FirstOrDefault(i => i.ClothingItemId == ids[pos]);
            if (piece is not null) piece.Position = pos;
            else outfit.Items.Add(new OutfitItem { ClothingItemId = ids[pos], Position = pos });
        }
        return await SaveAsync(ct);
    }

    [HttpDelete("{id:int}"), ValidateAntiForgeryToken]
    public async Task<IActionResult> Delete(int id, CancellationToken ct)
    {
        var outfit = await Mine.FirstOrDefaultAsync(o => o.Id == id, ct);
        if (outfit is null) return NotFound();
        db.Outfits.Remove(outfit);
        return await SaveAsync(ct);
    }

    private async Task<IActionResult> SaveAsync(CancellationToken ct)
    {
        try { await db.SaveChangesAsync(ct); return NoContent(); }
        catch (DbUpdateException) { return Conflict(); }
    }

    private IActionResult Invalid(string message)
    {
        ModelState.AddModelError("itemIds", message);
        return ValidationProblem(ModelState);
    }
}
