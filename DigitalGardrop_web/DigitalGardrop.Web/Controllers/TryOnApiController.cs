using System.Security.Claims;
using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.Services;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers;

[Authorize, ApiController, Route("api/tryon")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class TryOnApiController(ApplicationDbContext db, StyleAssistantService wardrobe,
    IWebHostEnvironment env, TryOnQueue queue, ITryOnProvider provider, TryOnProfileStore profiles, TryOn3DService models) : ControllerBase
{
    private int Owner => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 0;
    private IQueryable<TryOnResult> Mine => db.TryOnResults.Where(x => x.UserId == Owner);

    // Hiçbir liste sorgusu sonuç baytlarını çekmez.
    private IQueryable<TryOnDto> Summary(Guid? id = null) =>
        Mine.AsNoTracking().Where(x => !id.HasValue || x.Id == id)
            .OrderByDescending(x => x.CreatedAt).ThenByDescending(x => x.Id)
            .Select(x => new TryOnDto(x.Id, x.ClothingItemId, x.OutfitId, x.Title, x.Status.ToString(),
                x.ResultImageUrl, x.Error, DateTime.SpecifyKind(x.CreatedAt, DateTimeKind.Utc),
                x.FinishedAt == null ? null : DateTime.SpecifyKind(x.FinishedAt.Value, DateTimeKind.Utc)));

    [HttpGet("catalog")]
    public async Task<IActionResult> Catalog(CancellationToken ct)
    {
        var items = await wardrobe.AllOwnedPiecesAsync(Owner, ct);
        var outfits = await wardrobe.SavedOutfitsAsync(Owner, ct);
        var problems = new Dictionary<int, string>();
        foreach (var item in items)
            if (TryOnImages.Resolve(item.ImageUrl, Owner, env, out var reason) is null)
                problems[item.Id] = reason ?? "Fotoğraf kullanılamıyor.";

        var actualCounts = await db.Outfits.AsNoTracking().Where(o => o.UserId == Owner)
            .Select(o => new { o.Id, Count = o.Items.Count }).ToDictionaryAsync(o => o.Id, o => o.Count, ct);
        string? OutfitReason(StyleSavedOutfit o)
        {
            if (!actualCounts.TryGetValue(o.Id, out var actual) || actual != o.Items.Count)
                return "Kombinde artık sana ait olmayan veya bulunamayan parça var.";
            if (o.Items.Count is < 2 or > TryOnImages.MaxPieces)
                return $"Kombin {o.Items.Count} parça içeriyor; 2–{TryOnImages.MaxPieces} parça seç.";
            var missing = o.Items.Where(x => problems.ContainsKey(x.Id))
                .Select(x => $"{x.Name}: {problems[x.Id]}").ToList();
            return missing.Count == 0 ? null : string.Join(" ", missing);
        }

        return Ok(new
        {
            configured = provider.Configured,
            hasProfile = await profiles.GetAsync(Owner, ct) is not null,
            maxPieces = TryOnImages.MaxPieces,
            clothes = items.Select(x => new TryOnChoice(x.Id, x.Name, [x],
                !problems.ContainsKey(x.Id), problems.GetValueOrDefault(x.Id))).ToList(),
            outfits = outfits.Select(o =>
            {
                var reason = OutfitReason(o);
                return new TryOnChoice(o.Id, o.Name, o.Items, reason is null, reason);
            }).ToList()
        });
    }

    [HttpGet]
    public async Task<IActionResult> List(CancellationToken ct) => Ok(await Summary().ToListAsync(ct));

    [HttpGet("{id:guid}")]
    public async Task<IActionResult> StatusOf(Guid id, CancellationToken ct)
    {
        var row = await Summary(id).FirstOrDefaultAsync(ct);
        return row == null ? NotFound() : Ok(row);
    }

    [HttpGet("{id:guid}/image")]
    public async Task<IActionResult> Image(Guid id, CancellationToken ct)
    {
        var bytes = await Mine.Where(x => x.Id == id && x.Status == TryOnState.Succeeded)
            .Select(x => x.ResultImage).FirstOrDefaultAsync(ct);
        Response.Headers.XContentTypeOptions = "nosniff";
        return bytes is null ? NotFound() : File(bytes, "image/jpeg");
    }

    [HttpDelete("{id:guid}"), ValidateAntiForgeryToken]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct)
    {
        if (!await Mine.AnyAsync(x => x.Id == id, ct)) return NotFound();
        try { await models.Delete(Owner, id, ct); }
        catch (Exception ex) when (ex is TryOnException or HttpRequestException)
        { return Conflict(new { message = "Önce 3D hizmetindeki modeli silmek gerekiyor. API ayarlarını kontrol et." }); }
        int deleted = await Mine.Where(x => x.Id == id).ExecuteDeleteAsync(ct);
        return deleted == 1 ? NoContent() : NotFound();
    }

    [HttpPost, ValidateAntiForgeryToken, EnableRateLimiting("tryon")]
    [Consumes("multipart/form-data")]
    [RequestSizeLimit(TryOnImages.Limit + 65536)]
    [RequestFormLimits(MemoryBufferThreshold = TryOnImages.Limit + 65536, MultipartBodyLengthLimit = TryOnImages.Limit + 65536)]
    public async Task<IActionResult> Start([FromForm] TryOnInput input, CancellationToken ct)
    {
        if (!input.Consent) return Invalid("Fotoğrafların işlenmesi için onayın gerekiyor.");
        if (input.ClothingItemId.HasValue == input.OutfitId.HasValue)
            return Invalid("Bir kıyafet veya bir kombin seç.");
        TryOnProfile? savedProfile = null;
        if (input.UseSavedProfile)
        {
            savedProfile = await profiles.GetAsync(Owner, ct);
            if (savedProfile is null) return Invalid("Önce kişisel deneme profilini kaydet veya yeni bir fotoğraf seç.");
            if (input.Photo is not null || Request.Form.Files.Count != 0) return Invalid("Kayıtlı profil ile yeni fotoğrafı aynı istekte gönderme.");
        }
        else if (input.Photo is null || input.Photo.Length is <= 0 or > TryOnImages.Limit || Request.Form.Files.Count != 1)
            return Invalid("En fazla 5 MB boyutunda tek bir fotoğraf seç.");

        int owner = Owner;
        if (owner <= 0) return Unauthorized();
        var row = new TryOnResult { UserId = owner, ClothingItemId = input.ClothingItemId, OutfitId = input.OutfitId };
        List<(string Name, string? Url)> pieces;
        if (input.OutfitId is int outfitId)
        {
            var outfit = await db.Outfits.AsNoTracking().Where(x => x.UserId == owner && x.Id == outfitId)
                .Include(x => x.Items).ThenInclude(x => x.ClothingItem).FirstOrDefaultAsync(ct);
            if (outfit is null || outfit.Items.Any(i => i.ClothingItem.UserId != owner)) return NotFound();
            if (outfit.Items.Count is < 2 or > TryOnImages.MaxPieces)
                return Invalid($"Deneme için 2–{TryOnImages.MaxPieces} fotoğraflı parçadan oluşan bir kombin seç. Bu kombin {outfit.Items.Count} parça içeriyor.");
            pieces = outfit.Items.OrderBy(i => i.Position).Select(i => (i.ClothingItem.Name, i.ClothingItem.ImageUrl)).ToList();
            row.Title = outfit.Name;
        }
        else
        {
            var piece = await db.ClothingItems.AsNoTracking()
                .FirstOrDefaultAsync(x => x.UserId == owner && x.Id == input.ClothingItemId, ct);
            if (piece is null) return NotFound();
            pieces = [(piece.Name, piece.ImageUrl)];
            row.Title = piece.Name;
        }

        if (!queue.Reserve(owner, row.Id))
            return Conflict(new { message = "Devam eden bir deneme var veya sıra dolu. Biraz sonra tekrar dene." });
        bool queued = false;
        try
        {
            List<byte[]> images = savedProfile is null ? new() :
                new List<byte[]> { savedProfile.Front, savedProfile.Side, savedProfile.Back };
            if (savedProfile is null)
            {
                await using var stream = input.Photo!.OpenReadStream();
                images.Add(await TryOnImages.ReadAsync(stream, ct, 2048, 94));
            }
            if (savedProfile?.Face is { Length: > 0 } face) images.Add(face);
            int profileViewCount = savedProfile is null ? 0 : images.Count;
            foreach (var piece in pieces)
            {
                var path = TryOnImages.Resolve(piece.Url, owner, env, out var reason);
                if (path == null) return Invalid($"{piece.Name}: {reason}");
                try
                {
                    await using var file = System.IO.File.OpenRead(path);
                    images.Add(await TryOnImages.ReadAsync(file, ct));
                }
                catch (TryOnException ex) { return Invalid($"{piece.Name}: {ex.Message}"); }
                catch (Exception ex) when (ex is IOException or UnauthorizedAccessException)
                { return Invalid($"{piece.Name}: Fotoğraf okunamadı. Gardıroptan yeniden yükle."); }
            }
            db.Add(row);
            await db.SaveChangesAsync(ct);
            var measurements = savedProfile is null ? null :
                $"height {savedProfile.HeightCm}, chest {savedProfile.ChestCm}, waist {savedProfile.WaistCm}, hips {savedProfile.HipCm}";
            queued = queue.Enqueue(new TryOnJob(row.Id, owner, images, measurements, profileViewCount, savedProfile?.FaceArea));
            if (!queued)
            {
                await Mine.Where(x => x.Id == row.Id).ExecuteDeleteAsync(CancellationToken.None);
                return StatusCode(503);
            }
            return AcceptedAtAction(nameof(StatusOf), new { id = row.Id },
                new TryOnDto(row.Id, row.ClothingItemId, row.OutfitId, row.Title, "Pending", null, null, row.CreatedAt, null));
        }
        catch (TryOnException ex) { return Invalid(ex.Message); }
        catch (IOException) { return Invalid("Fotoğraf okunamadı. Fotoğrafı tekrar yükle."); }
        catch (UnauthorizedAccessException) { return Invalid("Kıyafet fotoğrafına erişilemiyor."); }
        catch (DbUpdateException) { return Conflict(new { message = "Kayıt değişti. Sayfayı yenileyip tekrar dene." }); }
        finally { if (!queued) queue.Release(owner); }
    }

    private IActionResult Invalid(string message)
    {
        ModelState.AddModelError("tryOn", message);
        return ValidationProblem(ModelState);
    }
}
