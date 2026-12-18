using System.Security.Claims;
using DigitalGardrop.Web.Services;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace DigitalGardrop.Web.Controllers;

[ApiController]
[Authorize]
[Route("api/styleassistant")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class StyleAssistantApiController(StyleAssistantService assistant, StyleChatService chat, IAntiforgery antiforgery) : ControllerBase
{
    [HttpGet("antiforgery-token")]
    public IActionResult Token() => Ok(new { requestToken = antiforgery.GetAndStoreTokens(HttpContext).RequestToken });

    [HttpPost("chat")]
    [ValidateAntiForgeryToken]
    [EnableRateLimiting("style-assistant")]
    [ProducesResponseType<StyleChatResponse>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status429TooManyRequests)]
    public async Task<IActionResult> Chat([FromBody] StyleChatRequest request, CancellationToken ct)
    {
        if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int id)) return Unauthorized();
        return Ok(await chat.ReplyAsync(id, request, ct));
    }

    [HttpPost("save-outfit")]
    [ValidateAntiForgeryToken]
    [EnableRateLimiting("style-assistant")]
    [ProducesResponseType<StyleSavedOutfit>(StatusCodes.Status201Created)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    public async Task<IActionResult> SaveOutfit([FromBody] StyleSaveOutfitRequest request, CancellationToken ct)
    {
        if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int id)) return Unauthorized();
        try
        {
            var outfit = await assistant.SaveOutfitAsync(id, request, ct);
            return Created("/Outfits/Details/" + outfit.Id, outfit);
        }
        catch (StyleSelectionException ex)
        {
            ModelState.AddModelError(nameof(request.ItemIds), ex.Message);
            return ValidationProblem(ModelState);
        }
    }

    [HttpPost("recommend")]
    [ValidateAntiForgeryToken]
    [EnableRateLimiting("style-assistant")]
    [ProducesResponseType<StyleSuggestion>(StatusCodes.Status200OK)]
    [ProducesResponseType(StatusCodes.Status400BadRequest)]
    [ProducesResponseType(StatusCodes.Status401Unauthorized)]
    [ProducesResponseType(StatusCodes.Status429TooManyRequests)]
    public async Task<IActionResult> Recommend([FromBody] StyleAssistantRequest request, CancellationToken ct)
    {
        if (!int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int id)) return Unauthorized();
        try { return Ok(await assistant.SuggestAsync(id, request, ct)); }
        catch (StyleSelectionException ex)
        {
            ModelState.AddModelError(nameof(request.SelectedIds), ex.Message);
            return ValidationProblem(ModelState);
        }
    }
}
