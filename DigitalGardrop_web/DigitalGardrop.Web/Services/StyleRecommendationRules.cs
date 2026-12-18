using System.Globalization;
using System.Text;
using System.Text.RegularExpressions;
using DigitalGardrop.Web.ViewModels;

namespace DigitalGardrop.Web.Services;

// Yerel öneri motoru; anahtar yokken veya AI servisi başarısızken de çalışır.
public static class StyleRecommendationRules
{
    private static readonly string[] Basic = ["ust giyim", "alt giyim", "ayakkabi"];
    private static readonly string[] Categories = ["ust giyim", "alt giyim", "ayakkabi", "dis giyim", "aksesuar"];
    private static readonly string[] BasicLabels = ["Üst Giyim", "Alt Giyim", "Ayakkabı"];
    private static readonly HashSet<string> Neutral = new(["siyah", "beyaz", "gri", "bej", "lacivert", "krem"]);

    public static string Normalize(string text)
    {
        var decomposed = text.ToLower(new CultureInfo("tr-TR")).Normalize(NormalizationForm.FormD);
        return string.Concat(decomposed.Where(c => CharUnicodeInfo.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark))
            .Replace('ı', 'i').Normalize(NormalizationForm.FormC).Trim();
    }

    private static bool Mentions(string text, params string[] terms) =>
        terms.Any(term => Regex.IsMatch(text, @"\b" + Regex.Escape(term) + @"\w*\b", RegexOptions.CultureInvariant));

    public static string Occasion(StyleAssistantRequest request)
    {
        if (request.Occasion != "auto") return request.Occasion;
        var p = Normalize(request.Prompt);
        if (Mentions(p, "resmi", "klasik", "dugun", "toplanti", "mulakat", "ofis")) return "formal";
        if (Mentions(p, "spor", "antrenman", "kosu", "yuruyus")) return "sport";
        return "casual";
    }

    public static string Climate(StyleAssistantRequest request, StyleWeather? weather)
    {
        if (request.Climate != "auto") return request.Climate;
        if (weather is not null)
            return weather.TemperatureC < 12 ? "cold" : weather.TemperatureC >= 25 ? "warm" : "mild";
        var p = Normalize(request.Prompt);
        if (Mentions(p, "soguk", "kis", "karli", "don")) return "cold";
        if (Mentions(p, "sicak", "yaz", "bunaltici")) return "warm";
        return "mild";
    }

    public static string OccasionLabel(string occasion) => occasion switch
    {
        "formal" => "Resmî / klasik", "sport" => "Spor", _ => "Günlük"
    };

    public static string ClimateLabel(string climate) => climate switch
    {
        "cold" => "Soğuk", "warm" => "Sıcak", _ => "Ilık"
    };

    public static string Group(StylePiece piece) => Normalize(piece.Category);

    private static int Score(StylePiece piece, string prompt, string occasion, string climate, string? anchor)
    {
        string style = Normalize(piece.Style), season = Normalize(piece.Season), color = Normalize(piece.Color);
        int score = occasion switch
        {
            "formal" => style is "resmi" or "klasik" ? 12 : style == "spor" ? -7 : 1,
            "sport" => style == "spor" ? 12 : style is "resmi" or "klasik" ? -7 : 2,
            _ => style == "gunluk" ? 10 : style == "spor" ? 4 : 1
        };
        if (season == "dort mevsim") score += 5;
        else if (climate == "cold") score += season == "kis" ? 9 : season == "yaz" ? -12 : 1;
        else if (climate == "warm") score += season == "yaz" ? 9 : season == "kis" ? -12 : 1;
        else score += season is "ilkbahar" or "sonbahar" ? 8 : 1;

        if (color.Length > 0 && Mentions(prompt, color)) score += 8;
        if (Neutral.Contains(color)) score += 2;
        if (anchor is not null)
            score += anchor == color || Neutral.Contains(anchor) || Neutral.Contains(color) ? 3 : -2;
        return score;
    }

    public static double OutfitScore(StyleSavedOutfit outfit, string prompt, string occasion, string climate)
    {
        if (outfit.Items.Count == 0) return double.NegativeInfinity;
        string normalized = Normalize(prompt);
        string anchor = Normalize(outfit.Items[0].Color);
        return outfit.Items.Average(p => Score(p, normalized, occasion, climate, anchor))
            - Missing(outfit.Items, climate).Count * 8
            + Math.Min(outfit.Items.Count, 5);
    }

    public static List<StylePiece> Recommend(IReadOnlyList<StylePiece> pieces,
        string prompt, string occasion, string climate)
    {
        var result = new List<StylePiece>();
        string? anchor = null;
        var normalized = Normalize(prompt);
        foreach (var category in Categories)
        {
            if (category == "dis giyim" && climate != "cold" &&
                !Mentions(normalized, "ceket", "mont", "dis giyim", "kaban")) continue;
            var best = pieces.Where(p => Group(p) == category)
                .OrderByDescending(p => Score(p, normalized, occasion, climate, anchor))
                .ThenBy(p => p.Id).FirstOrDefault();
            if (best is null) continue;
            result.Add(best);
            anchor ??= Normalize(best.Color);
        }

        // Özel kategorileri olan gardıroplarda eksik parçaları dürüstçe belirt.
        if (result.Count < 2)
            foreach (var piece in pieces.Where(p => !Categories.Contains(Group(p)))
                 .OrderByDescending(p => Score(p, normalized, occasion, climate, anchor)).ThenBy(p => p.Id))
            {
                if (result.Count >= 2) break;
                if (result.All(p => Group(p) != Group(piece))) result.Add(piece);
            }
        if (result.Count == 0 && pieces.Count > 0)
            result.Add(pieces.OrderByDescending(p => Score(p, normalized, occasion, climate, null)).First());
        return result;
    }

    public static List<string> Missing(IReadOnlyList<StylePiece> pieces, string climate)
    {
        var missing = Basic.Select((category, i) => new { category, label = BasicLabels[i] })
            .Where(x => !pieces.Any(p => Group(p) == x.category)).Select(x => x.label).ToList();
        if (climate == "cold" && !pieces.Any(p => Group(p) == "dis giyim")) missing.Add("Dış Giyim");
        return missing;
    }

    // Modelin uydurduğu, başkasına ait veya aynı kategoriyi tekrarlayan ID'leri kabul etme.
    public static List<StylePiece>? ValidateAiIds(IReadOnlyList<int> ids,
        IReadOnlyList<StylePiece> candidates, string climate)
    {
        if (ids.Count == 0 || ids.Count > 5 || ids.Distinct().Count() != ids.Count) return null;
        var byId = candidates.ToDictionary(p => p.Id);
        if (ids.Any(id => !byId.ContainsKey(id))) return null;
        var pieces = ids.Select(id => byId[id]).ToList();
        if (pieces.Select(Group).Distinct().Count() != pieces.Count) return null;
        var needed = Basic.Concat(climate == "cold" ? ["dis giyim"] : Array.Empty<string>());
        if (needed.Any(g => candidates.Any(p => Group(p) == g) && !pieces.Any(p => Group(p) == g))) return null;
        if (pieces.Count < 2 && candidates.Select(Group).Distinct().Count() >= 2) return null;
        return pieces;
    }
}
