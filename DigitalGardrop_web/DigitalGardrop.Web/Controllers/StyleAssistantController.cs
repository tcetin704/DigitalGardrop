using System.Security.Claims;
using DigitalGardrop.Web.Services;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;

namespace DigitalGardrop.Web.Controllers;

[Authorize]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class StyleAssistantController(StyleAssistantService assistant) : Controller
{
    private int? CurrentUser => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int id) ? id : null;

    [HttpGet]
    public async Task<IActionResult> Index(CancellationToken ct)
    {
        if (CurrentUser is not int id) return Unauthorized();
        return View(await assistant.PageAsync(id, new(), ct));
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    [EnableRateLimiting("style-assistant")]
    public async Task<IActionResult> Index([Bind(Prefix = "Request")] StyleAssistantRequest request, CancellationToken ct)
    {
        if (CurrentUser is not int id) return Unauthorized();
        var page = await assistant.PageAsync(id, request, ct);
        if (ModelState.IsValid)
        {
            try { page.Result = await assistant.SuggestAsync(id, request, ct); }
            catch (StyleSelectionException ex) { ModelState.AddModelError("Request.SelectedIds", ex.Message); }
        }
        return View(page);
    }
}
