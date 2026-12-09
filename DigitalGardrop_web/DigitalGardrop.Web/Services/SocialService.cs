using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using Microsoft.EntityFrameworkCore;
using System.ComponentModel.DataAnnotations;
namespace DigitalGardrop.Web.Services;
public record ShareRequest([Range(1,int.MaxValue)] int OutfitId, [Required, StringLength(1000)] string Text);
public record CommentRequest([Required, StringLength(500)] string Text);
public record SocialRow(int Id,int UserId,string Author,string OutfitName,string Text,bool IsPublic,DateTime CreatedAt,int LikeCount,int CommentCount,bool Liked);
public record SocialPiece(int Id,string Name,bool HasPhoto);
public record SocialComment(int Id,int UserId,string Author,string Text,DateTime CreatedAt);
public record SocialDetail(SocialRow Post,List<SocialPiece> Pieces,List<SocialComment> Comments,int CommentPage,bool MoreComments);
public record SocialPage(List<SocialRow> Posts,int Page,bool More);
public record SocialChoice(int Id,string Name);
public sealed class SocialService(ApplicationDbContext db)
{
    public const int PageSize = 10;
    public static int SafePage(int page) => Math.Clamp(page,1,10000);
    private IQueryable<Post> Visible(int uid) => db.Posts.Where(p => p.IsPublic || p.UserId == uid);
    private static IQueryable<SocialRow> Rows(IQueryable<Post> q,int uid) => q.Select(p => new SocialRow(p.Id,p.UserId,p.Author.DisplayName ?? "Kullanıcı",p.Outfit.Name,p.Text,p.IsPublic,p.CreatedAt,p.Likes.Count,p.Comments.Count,p.Likes.Any(l=>l.UserId==uid)));
    public async Task<SocialPage> Feed(int uid,int page,bool admin=false)
    {
        page=SafePage(page);
        var q = admin ? db.Posts : db.Posts.Where(p=>p.IsPublic);
        var rows=await Rows(q.AsNoTracking().OrderByDescending(p=>p.CreatedAt).ThenByDescending(p=>p.Id),uid).Skip((page-1)*PageSize).Take(PageSize+1).ToListAsync();
        return new(rows.Take(PageSize).ToList(),page,rows.Count>PageSize);
    }
    public async Task<SocialPage> Mine(int uid,int page)
    {
        page=SafePage(page);
        var rows=await Rows(db.Posts.AsNoTracking().Where(p=>p.UserId==uid).OrderByDescending(p=>p.CreatedAt).ThenByDescending(p=>p.Id),uid).Skip((page-1)*PageSize).Take(PageSize+1).ToListAsync();
        return new(rows.Take(PageSize).ToList(),page,rows.Count>PageSize);
    }
    public async Task<SocialDetail?> Detail(int uid,int id,int page=1,bool admin=false)
    {
        var q=admin?db.Posts:Visible(uid);
        var row=await Rows(q.AsNoTracking().Where(p=>p.Id==id),uid).SingleOrDefaultAsync();
        if(row is null) return null;
        var prefix=$"/uploads/clothing/{row.UserId}/";
        var pieces=await (from p in q where p.Id==id join i in db.OutfitItems on p.OutfitId equals i.OutfitId where i.ClothingItem.UserId==row.UserId orderby i.Position select new SocialPiece(i.ClothingItemId,i.ClothingItem.Name,i.ClothingItem.ImageUrl!=null && i.ClothingItem.ImageUrl.StartsWith(prefix))).ToListAsync();
        page=SafePage(page);
        var comments=await db.Comments.AsNoTracking().Where(c=>c.PostId==id).OrderByDescending(c=>c.CreatedAt).ThenByDescending(c=>c.Id).Skip((page-1)*20).Take(21).Select(c=>new SocialComment(c.Id,c.UserId,c.Author.DisplayName??"Kullanıcı",c.Text,c.CreatedAt)).ToListAsync();
        return new(row,pieces,comments.Take(20).ToList(),page,comments.Count>20);
    }
    public Task<List<SocialChoice>> Choices(int uid) => db.Outfits.AsNoTracking().Where(o=>o.UserId==uid && o.Items.Count>=2).OrderBy(o=>o.Name).Select(o=>new SocialChoice(o.Id,o.Name)).ToListAsync();
    public async Task<int> Share(int uid,ShareRequest request)
    {
        var text=request.Text?.Trim();
        if(string.IsNullOrWhiteSpace(text)||text.Length>1000) return -1;
        if(!await db.Outfits.AnyAsync(o=>o.Id==request.OutfitId && o.UserId==uid && o.Items.Count(i=>i.ClothingItem.UserId==uid)>=2)) return 0;
        var p=new Post{UserId=uid,OutfitId=request.OutfitId,Text=text,IsPublic=true}; db.Posts.Add(p);
        try { await db.SaveChangesAsync(); } catch(DbUpdateException) { db.Entry(p).State=EntityState.Detached; if(!await db.Outfits.AnyAsync(o=>o.Id==request.OutfitId&&o.UserId==uid)) return 0; throw; }
        return p.Id;
    }
    public async Task<bool> SetLike(int uid,int id,bool liked)
    {
        if(!await db.Posts.AnyAsync(p=>p.Id==id&&p.IsPublic)) return false;
        if(!liked) { await db.Likes.Where(l=>l.PostId==id&&l.UserId==uid).ExecuteDeleteAsync(); return true; }
        if(await db.Likes.AnyAsync(l=>l.PostId==id&&l.UserId==uid)) return true;
        var like=new Like{PostId=id,UserId=uid}; db.Likes.Add(like);
        try { await db.SaveChangesAsync(); } catch(DbUpdateException) { db.Entry(like).State=EntityState.Detached; if(!await db.Posts.AnyAsync(p=>p.Id==id&&p.IsPublic)) return false; if(!await db.Likes.AnyAsync(l=>l.PostId==id&&l.UserId==uid)) throw; }
        return true;
    }
    public async Task<int> AddComment(int uid,int id,string? value)
    {
        var text=value?.Trim(); if(string.IsNullOrWhiteSpace(text)||text.Length>500) return -1;
        if(!await db.Posts.AnyAsync(p=>p.Id==id&&p.IsPublic)) return 0;
        var c=new Comment{PostId=id,UserId=uid,Text=text}; db.Comments.Add(c);
        try { await db.SaveChangesAsync(); } catch(DbUpdateException) { db.Entry(c).State=EntityState.Detached; if(!await db.Posts.AnyAsync(p=>p.Id==id&&p.IsPublic)) return 0; throw; }
        return c.Id;
    }
    public Task<int> DeleteComment(int uid,int postId,int id,bool admin=false) => db.Comments.Where(c=>c.Id==id&&c.PostId==postId&&(admin||c.UserId==uid)).ExecuteDeleteAsync();
    public Task<int> DeletePost(int uid,int id,bool admin=false) => db.Posts.Where(p=>p.Id==id&&(admin||p.UserId==uid)).ExecuteDeleteAsync();
    public Task<int> Hide(int id) => db.Posts.Where(p=>p.Id==id).ExecuteUpdateAsync(s=>s.SetProperty(p=>p.IsPublic,false));
    public async Task<string?> Image(int uid,int postId,int pieceId,bool admin=false)
    {
        var q=admin?db.Posts:Visible(uid);
        var item=await (from p in q where p.Id==postId join i in db.OutfitItems on p.OutfitId equals i.OutfitId where i.ClothingItemId==pieceId&&i.ClothingItem.UserId==p.UserId select new {p.UserId,i.ClothingItem.ImageUrl}).FirstOrDefaultAsync();
        return item?.ImageUrl?.StartsWith($"/uploads/clothing/{item.UserId}/",StringComparison.Ordinal)==true?item.ImageUrl:null;
    }
}
