using System.Security.Claims;
using System.Text.Json;
using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.Services;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.AspNetCore.RateLimiting;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers;

[ApiController]
[Authorize]
[Route("api/styleassistant/conversations")]
[ResponseCache(NoStore = true, Location = ResponseCacheLocation.None)]
public sealed class StyleConversationsApiController(ApplicationDbContext db, StyleChatService chat) : ControllerBase
{
    private const int MaxConversations = 100;
    private const int MaxExchanges = 80;
    private const int MaxJsonLength = 1_500_000;
    private static readonly JsonSerializerOptions Json = new(JsonSerializerDefaults.Web);
    private int? Owner => int.TryParse(User.FindFirstValue(ClaimTypes.NameIdentifier), out int id) ? id : null;
    private static DateTime Utc(DateTime value) => DateTime.SpecifyKind(value, DateTimeKind.Utc);
    private static StyleConversationSummary Summary(StyleConversation c) => new(c.Id, c.Title, Utc(c.UpdatedAt));
    private static List<StyleConversationExchange> Read(StyleConversation c) =>
        JsonSerializer.Deserialize<List<StyleConversationExchange>>(c.ExchangesJson, Json) ?? [];

    [HttpGet]
    public async Task<IActionResult> List(CancellationToken ct)
    {
        if (Owner is not int owner) return Unauthorized();
        var list = await db.StyleConversations.AsNoTracking().Where(c => c.UserId == owner)
            .OrderByDescending(c => c.UpdatedAt).ThenByDescending(c => c.Id)
            .Select(c => new { c.Id, c.Title, c.UpdatedAt })
            .Take(MaxConversations).ToListAsync(ct);
        return Ok(list.Select(c => new StyleConversationSummary(c.Id, c.Title, Utc(c.UpdatedAt))));
    }

    [HttpGet("{id:guid}")]
    public async Task<IActionResult> Get(Guid id, CancellationToken ct)
    {
        if (Owner is not int owner) return Unauthorized();
        var c = await db.StyleConversations.AsNoTracking().SingleOrDefaultAsync(c => c.Id == id && c.UserId == owner, ct);
        if (c is null) return NotFound();
        return Ok(new StyleConversationDetail(c.Id, c.Title, Utc(c.UpdatedAt), Read(c)));
    }

    [HttpPost]
    [ValidateAntiForgeryToken]
    [EnableRateLimiting("style-assistant")]
    public async Task<IActionResult> Create([FromBody] StyleConversationMessageRequest request, CancellationToken ct)
    {
        if (Owner is not int owner) return Unauthorized();
        if (string.IsNullOrWhiteSpace(request.Message)) return BadRequest(new { message = "Mesajını yaz." });
        if (await db.StyleConversations.CountAsync(c => c.UserId == owner, ct) >= MaxConversations)
            return Conflict(new { message = "Arşivinde en fazla 100 sohbet olabilir. Yeni sohbet için eski bir sohbeti sil." });
        var c = new StyleConversation { UserId = owner, Title = MakeTitle(request.Message) };
        var answer = await Reply(owner, request, [], ct);
        var saved = Encode([new(request.Message.Trim(), answer, DateTime.UtcNow)]);
        if (saved is null) return Conflict(new { message = "Bu yanıt arşiv sınırını aşıyor. Daha kısa bir istek dene." });
        c.ExchangesJson = saved; c.UpdatedAt = DateTime.UtcNow; c.Revision = 1;
        db.StyleConversations.Add(c);
        await db.SaveChangesAsync(ct);
        return CreatedAtAction(nameof(Get), new { id = c.Id }, new { conversation = Summary(c), answer });
    }

    [HttpPost("{id:guid}/messages")]
    [ValidateAntiForgeryToken]
    [EnableRateLimiting("style-assistant")]
    public async Task<IActionResult> Append(Guid id, [FromBody] StyleConversationMessageRequest request, CancellationToken ct)
    {
        if (Owner is not int owner) return Unauthorized();
        var c = await db.StyleConversations.SingleOrDefaultAsync(c => c.Id == id && c.UserId == owner, ct);
        if (c is null) return NotFound();
        if (string.IsNullOrWhiteSpace(request.Message)) return BadRequest(new { message = "Mesajını yaz." });
        var exchanges = Read(c);
        if (exchanges.Count >= MaxExchanges)
            return Conflict(new { message = "Bu sohbet doldu. Yeni sohbet başlatabilirsin." });
        var answer = await Reply(owner, request, exchanges, ct);
        exchanges.Add(new(request.Message.Trim(), answer, DateTime.UtcNow));
        var saved = Encode(exchanges);
        if (saved is null) return Conflict(new { message = "Bu sohbetin arşiv sınırına ulaşıldı. Yeni sohbet başlatabilirsin." });
        c.ExchangesJson = saved; c.UpdatedAt = DateTime.UtcNow; c.Revision++;
        try { await db.SaveChangesAsync(ct); }
        catch (DbUpdateConcurrencyException) { return Changed(); }
        return Ok(new { conversation = Summary(c), answer });
    }

    [HttpPut("{id:guid}")]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Rename(Guid id, StyleConversationRenameRequest request, CancellationToken ct)
    {
        if (Owner is not int owner) return Unauthorized();
        var c = await db.StyleConversations.SingleOrDefaultAsync(c => c.Id == id && c.UserId == owner, ct);
        if (c is null) return NotFound();
        if (string.IsNullOrWhiteSpace(request.Title)) return BadRequest(new { message = "Sohbet adı boş olamaz." });
        c.Title = request.Title.Trim(); c.Revision++;
        try { await db.SaveChangesAsync(ct); }
        catch (DbUpdateConcurrencyException) { return Changed(); }
        return Ok(Summary(c));
    }

    [HttpDelete("{id:guid}")]
    [ValidateAntiForgeryToken]
    public async Task<IActionResult> Delete(Guid id, CancellationToken ct)
    {
        if (Owner is not int owner) return Unauthorized();
        int count = await db.StyleConversations.Where(c => c.Id == id && c.UserId == owner).ExecuteDeleteAsync(ct);
        return count == 0 ? NotFound() : NoContent();
    }

    private IActionResult Changed() => Conflict(new { message = "Sohbet başka bir sekmede değişti. Arşivden tekrar aç." });
    private static string? Encode(List<StyleConversationExchange> exchanges)
    {
        var json = JsonSerializer.Serialize(exchanges, Json);
        return json.Length <= MaxJsonLength ? json : null;
    }
    private static string MakeTitle(string message)
    {
        string title = string.Join(" ", message.Trim().Split((char[]?)null, StringSplitOptions.RemoveEmptyEntries));
        if (title.Length <= 60) return title;
        int cut = char.IsHighSurrogate(title[59]) ? 59 : 60;
        return title[..cut] + "…";
    }
    private async Task<StyleChatResponse> Reply(int owner, StyleConversationMessageRequest request,
        List<StyleConversationExchange> exchanges, CancellationToken ct)
    {
        var history = new List<StyleChatTurn>();
        foreach (var exchange in exchanges.TakeLast(4))
        {
            var answer = exchange.Answer;
            var text = answer.Message;
            if (text.Length > 1800) text = text[..(char.IsHighSurrogate(text[1799]) ? 1799 : 1800)];
            history.Add(new() { Role = "user", Text = exchange.Message });
            history.Add(new() { Role = "assistant", Text = text, Intent = answer.Intent,
                ItemIds = answer.Intent is "outfit" or "save" or "advice"
                    ? answer.Items.Select(i => i.Id).Distinct().Take(5).ToList() : [] });
        }
        return await chat.ReplyAsync(owner, new StyleChatRequest {
            Message = request.Message, AllowExternalAi = request.AllowExternalAi, History = history
        }, ct);
    }
}
