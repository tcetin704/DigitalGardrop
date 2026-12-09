using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
namespace DigitalGardrop.Web.Controllers;
[Authorize(Roles="Admin")]
public sealed class SocialModerationController(SocialService social) : Controller
{
    [HttpGet] public async Task<IActionResult> Index(int page=1) => View(await social.Feed(0,page,true));
    [HttpGet] public async Task<IActionResult> Details(int id,int page=1)
    { var result=await social.Detail(0,id,page,true); return result is null?NotFound():View(result); }
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> Hide(int id) => await social.Hide(id)>0?RedirectToAction(nameof(Index)):NotFound();
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> Delete(int id) => await social.DeletePost(0,id,true)>0?RedirectToAction(nameof(Index)):NotFound();
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> DeleteComment(int id,int commentId) => await social.DeleteComment(0,id,commentId,true)>0?RedirectToAction(nameof(Details),new{id}):NotFound();
}
