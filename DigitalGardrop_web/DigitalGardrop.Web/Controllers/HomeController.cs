using System.Diagnostics;
using Microsoft.AspNetCore.Mvc;
using DigitalGardrop.Web.Models;

namespace DigitalGardrop.Web.Controllers;

public class HomeController : Controller
{
    public IActionResult Index() =>
        User.Identity?.IsAuthenticated == true
            ? RedirectToAction("Index", "ClothingItems")
            : RedirectToAction("Login", "Account");

    public IActionResult Privacy() => View();

    [ResponseCache(Duration = 0, Location = ResponseCacheLocation.None, NoStore = true)]
    public IActionResult Error()
    {
        return View(new ErrorViewModel { RequestId = Activity.Current?.Id ?? HttpContext.TraceIdentifier });
    }
}
