using System.Security.Claims;
using System.Text.RegularExpressions;
using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
namespace DigitalGardrop.Web.Controllers;
[Authorize]
public sealed class SocialController(SocialService social,IWebHostEnvironment env) : Controller
{
    private int Uid => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier),out var n)?n:0;
    [HttpGet] public async Task<IActionResult> Index(int page=1) => Uid<=0?Forbid():View(await social.Feed(Uid,page));
    [HttpGet] public async Task<IActionResult> Mine(int page=1) => Uid<=0?Forbid():View("Index",await social.Mine(Uid,page));
    [HttpGet] public async Task<IActionResult> Create(int outfitId=0)
    {
        if(Uid<=0) return Forbid(); ViewBag.Choices=await social.Choices(Uid); return View(new ShareRequest(outfitId,""));
    }
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> Create(int outfitId,string? text)
    {
        if(Uid<=0) return Forbid(); var input=new ShareRequest(outfitId,text??"");
        var id=ModelState.IsValid?await social.Share(Uid,input):-1;
        if(id>0) return RedirectToAction(nameof(Details),new{id});
        ModelState.AddModelError("",id==0?"Kombin bulunamadı, size ait değil veya en az iki parçalı değil.":"Geçerli bir kombin ve 1–1000 karakter açıklama girin.");
        ViewBag.Choices=await social.Choices(Uid); return View(input);
    }
    [HttpGet] public async Task<IActionResult> Details(int id,int page=1)
    {
        if(Uid<=0) return Forbid(); var item=await social.Detail(Uid,id,page); return item is null?NotFound():View(item);
    }
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> Like(int id,bool liked)
    {
        if(Uid<=0) return Forbid(); if(!ModelState.IsValid) return BadRequest(); return await social.SetLike(Uid,id,liked)?RedirectToAction(nameof(Details),new{id}):NotFound();
    }
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> Comment(int id,string? text)
    {
        if(Uid<=0) return Forbid(); var result=await social.AddComment(Uid,id,text);
        if(result==0) return NotFound(); if(result<0) { TempData["SocialError"]="Yorum 1–500 karakter olmalı."; }
        return RedirectToAction(nameof(Details),new{id});
    }
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> DeleteComment(int id,int commentId)
    {
        if(Uid<=0) return Forbid(); return await social.DeleteComment(Uid,id,commentId)>0?RedirectToAction(nameof(Details),new{id}):NotFound();
    }
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> Delete(int id)
    {
        if(Uid<=0) return Forbid(); return await social.DeletePost(Uid,id)>0?RedirectToAction(nameof(Mine)):NotFound();
    }
    // A shared post is the authorization boundary. No remote URL fetch and no arbitrary filesystem path.
    [HttpGet] public async Task<IActionResult> Photo(int id,int pieceId)
    {
        if(Uid<=0) return Forbid();
        var url=await social.Image(Uid,id,pieceId,User.IsInRole("Admin"));
        if(url is null || !Regex.IsMatch(url,@"^/uploads/clothing/[1-9][0-9]*/[A-Za-z0-9_-]+\.(jpg|jpeg|png|webp)$",RegexOptions.IgnoreCase|RegexOptions.CultureInvariant)) return NotFound();
        var file=env.WebRootFileProvider.GetFileInfo(url.TrimStart('/')); if(!file.Exists||file.IsDirectory) return NotFound();
        var mime=Path.GetExtension(url).ToLowerInvariant() switch { ".png"=>"image/png", ".webp"=>"image/webp", _=>"image/jpeg" };
        Response.Headers["Cache-Control"]="private, no-store"; Response.Headers["X-Content-Type-Options"]="nosniff";
        return File(file.CreateReadStream(),mime);
    }
}
