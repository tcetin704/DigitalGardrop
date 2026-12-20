using System.Security.Claims;
using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers;

[Authorize, ApiController, Route("api/tryon/{id:guid}/3d")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class TryOn3DApiController(ApplicationDbContext db, TryOn3DService models) : ControllerBase
{
    private int Owner => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out var id) ? id : 0;
    private IQueryable<TryOnResult> Mine(Guid id) => db.TryOnResults.AsNoTracking()
        .Where(x => x.Id == id && x.UserId == Owner && x.Status == TryOnState.Succeeded);

    [HttpGet]
    public async Task<IActionResult> Status(Guid id, CancellationToken ct)
    {
        if (Owner <= 0 || !await Mine(id).AnyAsync(ct)) return NotFound();
        return Ok(await models.Status(Owner, id, ct));
    }

    public sealed record StartInput(bool Consent);
    [HttpPost, ValidateAntiForgeryToken, EnableRateLimiting("tryon")]
    public async Task<IActionResult> Start(Guid id, [FromBody] StartInput input, CancellationToken ct)
    {
        if (!input.Consent) return BadRequest(new { message = "3D için görseli Meshy'ye gönderme onayı gerekli." });
        if (Owner <= 0) return Unauthorized();
        var image = await Mine(id).Select(x => x.ResultImage).FirstOrDefaultAsync(ct);
        if (image is null) return NotFound();
        try { return Accepted(await models.Start(Owner, id, image, ct)); }
        catch (TryOnException ex) { return BadRequest(new { message = ex.Message }); }
    }

    [HttpGet("model")]
    public async Task<IActionResult> Model(Guid id, CancellationToken ct)
    {
        if (Owner <= 0 || !await Mine(id).AnyAsync(ct)) return NotFound();
        string path = models.ModelPath(Owner, id);
        if (!System.IO.File.Exists(path)) return NotFound();
        Response.Headers.XContentTypeOptions = "nosniff";
        return PhysicalFile(path, "model/gltf-binary", enableRangeProcessing: true);
    }

    [HttpDelete, ValidateAntiForgeryToken]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct)
    {
        if (Owner <= 0 || !await Mine(id).AnyAsync(ct)) return NotFound();
        try { await models.Delete(Owner, id, ct); return NoContent(); }
        catch (Exception ex) when (ex is TryOnException or HttpRequestException)
        { return Conflict(new { message = "3D modeli sağlayıcıdan silinemedi. Anahtarı ve bağlantıyı kontrol et." }); }
    }
}
