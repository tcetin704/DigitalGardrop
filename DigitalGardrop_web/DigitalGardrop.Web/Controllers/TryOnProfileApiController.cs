using System.Security.Claims;
using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace DigitalGardrop.Web.Controllers;

[Authorize, ApiController, Route("api/tryon/profile")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class TryOnProfileApiController(TryOnProfileStore profiles) : ControllerBase
{
    private int Owner => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 0;

    [HttpGet]
    public async Task<IActionResult> Get(CancellationToken ct)
    {
        if (Owner <= 0) return Unauthorized();
        var profile = await profiles.GetAsync(Owner, ct);
        if (profile is null) return Ok(new { configured = false, hasFace = false });
        return Ok(new
        {
            configured = true,
            hasFace = profile.Face is { Length: > 0 },
            faceArea = profile.FaceArea,
            profile.HeightCm,
            profile.ChestCm,
            profile.WaistCm,
            profile.HipCm,
            profile.UpdatedAt
        });
    }

    // Owner-only preview for selecting a protected area on the saved front photo.
    [HttpGet("front")]
    public async Task<IActionResult> Front(CancellationToken ct)
    {
        if (Owner <= 0) return Unauthorized();
        var profile = await profiles.GetAsync(Owner, ct);
        if (profile is null) return NotFound();
        Response.Headers.XContentTypeOptions = "nosniff";
        return File(profile.Front, "image/jpeg");
    }

    [HttpPost, ValidateAntiForgeryToken, EnableRateLimiting("tryon")]
    [RequestSizeLimit(24 * 1024 * 1024)]
    [RequestFormLimits(MemoryBufferThreshold = 24 * 1024 * 1024, MultipartBodyLengthLimit = 6 * 1024 * 1024)]
    [Consumes("multipart/form-data")]
    public async Task<IActionResult> Save([FromForm] SaveTryOnProfile input, CancellationToken ct)
    {
        if (Owner <= 0) return Unauthorized();
        if (!input.Consent) return BadRequest(new { message = "Profil fotoğraflarını güvenli biçimde saklamak için onay gerekiyor." });
        if (input.HeightCm is < 120 or > 230 || input.ChestCm is < 50 or > 180 ||
            input.WaistCm is < 40 or > 180 || input.HipCm is < 50 or > 200)
            return BadRequest(new { message = "Boy ve çevre ölçülerini belirtilen aralıklarda gir." });

        var bodyCount = new[] { input.Front, input.Side, input.Back }.Count(file => file is not null);
        if (Request.Form.Files.Count != bodyCount + (input.Face is null ? 0 : 1))
            return BadRequest(new { message = "Geçersiz fotoğraf alanı." });
        if (bodyCount != 0 && bodyCount != 3)
            return BadRequest(new { message = "Vücut fotoğraflarını değiştirirken ön, yan ve arkadan üç fotoğrafı birlikte seç." });
        try
        {
            var previous = await profiles.GetAsync(Owner, ct);
            if (previous is null && bodyCount != 3)
                return BadRequest(new { message = "İlk kayıt için ön, yan ve arka fotoğraflar gerekiyor." });

            // Older 3-photo clients remain compatible. The web form asks for a fourth portrait
            // and existing users can add it without re-uploading their full body pictures.
            var front = input.Front is null ? previous!.Front : await Read(input.Front, "Önden fotoğraf", 2048, ct);
            var side = input.Side is null ? previous!.Side : await Read(input.Side, "Yandan fotoğraf", 1536, ct);
            var back = input.Back is null ? previous!.Back : await Read(input.Back, "Arkadan fotoğraf", 1536, ct);
            var face = input.Face is null ? previous?.Face : await Read(input.Face, "Yakın plan yüz", 2048, ct);

            // An old rectangle must never be reused on a different front photograph.
            TryOnFaceArea? area = bodyCount == 0 ? previous?.FaceArea : null;
            if (input.UpdateFaceArea)
            {
                if (input.FaceX is null && input.FaceY is null && input.FaceWidth is null && input.FaceHeight is null)
                    area = null;
                else if (input.FaceX is int x && input.FaceY is int y && input.FaceWidth is int w && input.FaceHeight is int h)
                {
                    area = new TryOnFaceArea(x, y, w, h);
                    if (!area.IsValid) return BadRequest(new { message = "Yüz koruma alanını fotoğraf üzerinde yeniden işaretle." });
                }
                else return BadRequest(new { message = "Yüz alanı bilgileri eksik." });
            }

            await profiles.SaveAsync(new TryOnProfile(Owner, front, side, back, input.HeightCm,
                input.ChestCm, input.WaistCm, input.HipCm, DateTime.UtcNow, face, area), ct);
            return Ok(new { configured = true, hasFace = face is { Length: > 0 }, faceArea = area,
                message = "Kişisel deneme profilin şifreli olarak kaydedildi." });
        }
        catch (TryOnException ex) { return BadRequest(new { message = ex.Message }); }
    }

    [HttpDelete, ValidateAntiForgeryToken]
    public IActionResult Delete()
    {
        if (Owner <= 0) return Unauthorized();
        profiles.Delete(Owner);
        return NoContent();
    }

    private static async Task<byte[]> Read(IFormFile file, string label, int maxEdge, CancellationToken ct)
    {
        if (file.Length is <= 0 or > TryOnImages.Limit) throw new TryOnException($"{label}: fotoğraf boş veya 5 MB sınırını aşıyor.");
        try
        {
            await using var stream = file.OpenReadStream();
            return await TryOnImages.ReadAsync(stream, ct, maxEdge, 94);
        }
        catch (TryOnException ex) { throw new TryOnException($"{label}: {ex.Message}"); }
    }
}

public sealed class SaveTryOnProfile
{
    public IFormFile? Front { get; set; }
    public IFormFile? Side { get; set; }
    public IFormFile? Back { get; set; }
    public IFormFile? Face { get; set; }
    public bool UpdateFaceArea { get; set; }
    public int? FaceX { get; set; }
    public int? FaceY { get; set; }
    public int? FaceWidth { get; set; }
    public int? FaceHeight { get; set; }
    public int HeightCm { get; set; }
    public int ChestCm { get; set; }
    public int WaistCm { get; set; }
    public int HipCm { get; set; }
    public bool Consent { get; set; }
}
