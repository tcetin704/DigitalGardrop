using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;

namespace DigitalGardrop.Web.Controllers;

[Authorize]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class TryOnController : Controller
{
    public IActionResult Index() => View();
    public IActionResult Podium() => View();
}
