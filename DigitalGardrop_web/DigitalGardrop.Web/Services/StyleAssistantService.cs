using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.ViewModels;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Services;

public sealed class StyleSelectionException(string message) : Exception(message);

public sealed class StyleAssistantService(ApplicationDbContext db, StyleExternalServices external)
{
    private const int Limit = 120;

    private IQueryable<ClothingItem> OwnItems(int userId) => db.ClothingItems.AsNoTracking()
        .Where(p => p.UserId == userId);

    private static IQueryable<StylePiece> ToPieces(IQueryable<ClothingItem> query) => query.Select(p => new StylePiece(p.Id, p.Name,
            p.CategoryEntity != null ? p.CategoryEntity.Name : p.Category,
            p.Color, p.Season, p.Style, p.ImageUrl));

    // Listeleme için 120/5 öneri sınırı yok; her sorgu gerçek kullanıcı sahipliğine bağlıdır.
    public Task<List<StylePiece>> AllOwnedPiecesAsync(int userId, CancellationToken ct) =>
        ToPieces(OwnItems(userId).OrderByDescending(p => p.Id)).ToListAsync(ct);

    public async Task<List<StyleSavedOutfit>> SavedOutfitsAsync(int userId, CancellationToken ct)
    {
        var pieces = (await AllOwnedPiecesAsync(userId, ct)).ToDictionary(p => p.Id);
        var outfits = await db.Outfits.AsNoTracking().Where(o => o.UserId == userId)
            .Include(o => o.Items).OrderByDescending(o => o.CreatedAt).ThenByDescending(o => o.Id).ToListAsync(ct);
        return outfits.Select(o => new StyleSavedOutfit(o.Id, o.Name,
            o.Items.OrderBy(i => i.Position).Where(i => pieces.ContainsKey(i.ClothingItemId))
                .Select(i => pieces[i.ClothingItemId]).ToList())).ToList();
    }

    public async Task<StyleSavedOutfit> SaveOutfitAsync(int userId, StyleSaveOutfitRequest request, CancellationToken ct, string? description = "Stil asistanından kaydedildi.")
    {
        var name = request.Name?.Trim() ?? "";
        var ids = request.ItemIds;
        if (name.Length is < 3 or > 80 || ids is null || ids.Count is < 2 or > 30 ||
            ids.Any(id => id <= 0) || ids.Distinct().Count() != ids.Count)
            throw new StyleSelectionException("Kombin adı 3–80 karakter, seçim 2–30 farklı kıyafet olmalıdır.");
        var owned = (await ToPieces(OwnItems(userId).Where(p => ids.Contains(p.Id))).ToListAsync(ct))
            .ToDictionary(p => p.Id);
        if (owned.Count != ids.Count)
            throw new StyleSelectionException("Kıyafetlerden biri silinmiş veya sana ait değil.");
        var outfit = new Outfit { UserId = userId, Name = name, Description = description?.Trim() };
        for (int i = 0; i < ids.Count; i++)
            outfit.Items.Add(new OutfitItem { ClothingItemId = ids[i], Position = i });
        db.Outfits.Add(outfit);
        try { await db.SaveChangesAsync(ct); }
        catch (DbUpdateException) { throw new StyleSelectionException("Kombin kaydedilemedi. Gardırobunu kontrol et."); }
        return new(outfit.Id, outfit.Name, ids.Select(id => owned[id]).ToList());
    }

    public async Task<StyleAssistantPage> PageAsync(int userId, StyleAssistantRequest request, CancellationToken ct)
    {
        var choices = await ToPieces(OwnItems(userId).OrderBy(p => p.Id).Take(Limit + 1)).ToListAsync(ct);
        return new()
        {
            Request = request,
            Choices = choices.Take(Limit).ToList(),
            HasMore = choices.Count > Limit,
            AiConfigured = external.AiConfigured
        };
    }

    public async Task<StyleSuggestion> SuggestAsync(int userId, StyleAssistantRequest request, CancellationToken ct)
    {
        if (request.SelectedIds is null || request.SelectedIds.Count > 30 ||
            request.SelectedIds.Any(id => id <= 0) || request.SelectedIds.Distinct().Count() != request.SelectedIds.Count)
            throw new StyleSelectionException("En fazla 30 farklı, geçerli kıyafet seçebilirsin.");

        var warnings = new List<string>();
        var query = OwnItems(userId);
        List<StylePiece> items;
        if (request.SelectedIds.Count > 0)
        {
            items = await ToPieces(query.Where(p => request.SelectedIds.Contains(p.Id)).OrderBy(p => p.Id)).ToListAsync(ct);
            if (items.Count != request.SelectedIds.Count)
                throw new StyleSelectionException("Seçilen kıyafetlerden biri bulunamadı veya sana ait değil.");
        }
        else
        {
            items = await ToPieces(query.OrderBy(p => p.Id).Take(Limit + 1)).ToListAsync(ct);
            if (items.Count > Limit)
            {
                warnings.Add("Otomatik öneri ilk 120 kıyafetle sınırlandırıldı.");
                items = items.Take(Limit).ToList();
            }
        }

        var occasion = StyleRecommendationRules.Occasion(request);
        StyleWeather? weather = null;
        string climate = StyleRecommendationRules.Climate(request, null);
        if (items.Count == 0)
            return new("local", "Gardırobun boş. Öneri almak için önce kıyafet ekle.", occasion, climate,
                null, [], StyleRecommendationRules.Missing([], climate), warnings);
        if (!string.IsNullOrWhiteSpace(request.City))
        {
            var lookup = await external.GetWeatherAsync(request.City, ct);
            weather = lookup.Weather;
            if (lookup.Warning is not null) warnings.Add(lookup.Warning);
        }
        climate = StyleRecommendationRules.Climate(request, weather);
        var chosen = StyleRecommendationRules.Recommend(items, request.Prompt, occasion, climate);
        string source = "local";

        if (request.AllowExternalAi)
        {
            var ai = await external.SelectAsync(items, request.Prompt, occasion, climate, ct);
            if (ai.Warning is not null) warnings.Add(ai.Warning);
            if (ai.Ids is not null)
            {
                var validated = StyleRecommendationRules.ValidateAiIds(ai.Ids, items, climate);
                if (validated is not null)
                {
                    chosen = validated;
                    source = "ai";
                }
                else warnings.Add("AI cevabında geçersiz veya eksik kıyafet seçimi tespit edildi. Yerel öneri kullanıldı.");
            }
        }
        var missing = StyleRecommendationRules.Missing(chosen, climate);
        var message = $"Talebin için {StyleRecommendationRules.OccasionLabel(occasion).ToLowerInvariant()} stilinde, " +
            $"{StyleRecommendationRules.ClimateLabel(climate).ToLowerInvariant()} hava bağlamına göre gardırobundan {chosen.Count} parça seçtim.";
        if (missing.Count > 0) message += " Eksik kategoriler nedeniyle bu öneri tam bir kombin olmayabilir.";

        return new(source, message, occasion, climate, weather, chosen, missing, warnings);
    }
}
