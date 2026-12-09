using System.Security.Claims;
using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Antiforgery;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
namespace DigitalGardrop.Web.Controllers;
[Authorize,ApiController,Route("api/posts")]
public sealed class SocialPostsApiController(SocialService social,IAntiforgery antiforgery) : ControllerBase
{
    private int Uid => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier),out var n)?n:0;
    [HttpGet("antiforgery-token")] public IActionResult Token() => Ok(new {requestToken=antiforgery.GetAndStoreTokens(HttpContext).RequestToken});
    [HttpGet] public async Task<IActionResult> Feed(int page=1) => Uid<=0?Forbid():Ok(await social.Feed(Uid,page));
    [HttpGet("{id:int}")] public async Task<IActionResult> Detail(int id,int page=1)
    { if(Uid<=0) return Forbid(); var result=await social.Detail(Uid,id,page); return result is null?NotFound():Ok(result); }
    [HttpPost,ValidateAntiForgeryToken] public async Task<IActionResult> Share([FromBody] ShareRequest input)
    { if(Uid<=0) return Forbid(); var id=await social.Share(Uid,input); return id<0?BadRequest(new{error="Geçersiz açıklama"}):id==0?NotFound():CreatedAtAction(nameof(Detail),new{id},new{id}); }
    [HttpPut("{id:int}/like"),ValidateAntiForgeryToken] public async Task<IActionResult> Like(int id) => Uid<=0?Forbid():await social.SetLike(Uid,id,true)?NoContent():NotFound();
    [HttpDelete("{id:int}/like"),ValidateAntiForgeryToken] public async Task<IActionResult> Unlike(int id) => Uid<=0?Forbid():await social.SetLike(Uid,id,false)?NoContent():NotFound();
    [HttpPost("{id:int}/comments"),ValidateAntiForgeryToken] public async Task<IActionResult> Comment(int id,[FromBody] CommentRequest input)
    { if(Uid<=0) return Forbid(); var commentId=await social.AddComment(Uid,id,input.Text); return commentId<0?BadRequest():commentId==0?NotFound():StatusCode(201,new{id=commentId}); }
    [HttpDelete("{id:int}/comments/{commentId:int}"),ValidateAntiForgeryToken] public async Task<IActionResult> DeleteComment(int id,int commentId) => Uid<=0?Forbid():await social.DeleteComment(Uid,id,commentId)>0?NoContent():NotFound();
    [HttpDelete("{id:int}"),ValidateAntiForgeryToken] public async Task<IActionResult> Delete(int id) => Uid<=0?Forbid():await social.DeletePost(Uid,id)>0?NoContent():NotFound();
}
