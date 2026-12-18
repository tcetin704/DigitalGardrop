using System.Text.RegularExpressions;
using DigitalGardrop.Web.ViewModels;

namespace DigitalGardrop.Web.Services;

public sealed class StyleChatService(StyleAssistantService wardrobeService, StyleExternalServices external)
{
    // Yalnız kullanıcının mesajında geçen şehir. Konum izni veya cihaz/IP konumu yok.
    private static readonly string[] Cities = "Adana|Adıyaman|Afyonkarahisar|Ağrı|Aksaray|Amasya|Ankara|Antalya|Ardahan|Artvin|Aydın|Balıkesir|Bartın|Batman|Bayburt|Bilecik|Bingöl|Bitlis|Bolu|Burdur|Bursa|Çanakkale|Çankırı|Çorum|Denizli|Diyarbakır|Düzce|Edirne|Elazığ|Erzincan|Erzurum|Eskişehir|Gaziantep|Giresun|Gümüşhane|Hakkari|Hatay|Iğdır|Isparta|İstanbul|İzmir|Kahramanmaraş|Karabük|Karaman|Kars|Kastamonu|Kayseri|Kırıkkale|Kırklareli|Kırşehir|Kilis|Kocaeli|Konya|Kütahya|Malatya|Manisa|Mardin|Mersin|Muğla|Muş|Nevşehir|Niğde|Ordu|Osmaniye|Rize|Sakarya|Samsun|Siirt|Sinop|Sivas|Şanlıurfa|Şırnak|Tekirdağ|Tokat|Trabzon|Tunceli|Uşak|Van|Yalova|Yozgat|Zonguldak|Paris|Londra|London|Berlin|Roma|Madrid|Lizbon|Lisbon|Porto|Amsterdam|Brüksel|Viyana|Prag|New York|Dubai|Tokyo".Split('|');

    private static string Norm(string message) => StyleRecommendationRules.Normalize(message);
    private static bool Has(string message, params string[] words) =>
        words.Any(word => Regex.IsMatch(Norm(message), @"\b" + Regex.Escape(word) + @"\w*\b", RegexOptions.CultureInvariant));

    public static string? FindCity(string message)
    {
        // Şehir adı Türkiye dışındaysa doğal "şehir: Paris" yazımı da kabul edilir.
        var explicitCity = Regex.Match(message, @"(?:^|\b)(?:şehir|sehir|konum)\s*:\s*([\p{L}][\p{L} -]{1,49})(?=\s*[,.;!?]|$)",
            RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
        if (explicitCity.Success) return explicitCity.Groups[1].Value.Trim();

        string normalized = Norm(message);
        // Çıplak şehir adı veya ekli yer adı (Ankara'da) tanınır.
        return Cities.OrderByDescending(c => c.Length)
            .FirstOrDefault(c => Regex.IsMatch(normalized, @"\b" + Regex.Escape(Norm(c)) + @"(?:['’]?(?:daki|deki|taki|teki|da|de|ta|te))?\b"));
    }

    private static string? ExplicitOccasion(string message)
    {
        if (Has(message, "spor", "antrenman", "kosu", "yuruyus")) return "sport";
        if (Has(message, "resmi", "klasik", "dugun", "toplanti", "mulakat", "ofis")) return "formal";
        if (Has(message, "gunluk", "rahat", "casual")) return "casual";
        return null;
    }

    private static string? ExplicitClimate(string message)
    {
        if (Has(message, "soguk", "kis", "karli")) return "cold";
        if (Has(message, "sicak", "yaz", "bunaltici")) return "warm";
        if (Has(message, "ilik", "bahar")) return "mild";
        return null;
    }

    public static (string Occasion, string? Climate) ResolveContext(string message, IReadOnlyList<StyleChatTurn> history)
    {
        var prior = history.Where(t => t.Role == "user").Select(t => t.Text).Reverse().ToList();
        string occasion = ExplicitOccasion(message) ?? prior.Select(ExplicitOccasion).FirstOrDefault(v => v is not null) ?? "casual";
        string? climate = ExplicitClimate(message) ?? prior.Select(ExplicitClimate).FirstOrDefault(v => v is not null);
        return (occasion, climate);
    }

    private static bool IsWeatherRequest(string text) =>
        Has(text, "hava", "sicaklik", "derece", "yagmur", "karli", "yagis", "ruzgar", "bugun", "yarin");

    public static int? ForecastDay(string message)
    {
        if (Has(message, "obur gun", "ertesi gun", "yarindan sonra")) return 2;
        if (Has(message, "yarin")) return 1;
        if (Has(message, "bugun")) return 0;
        return null;
    }

    public static bool IsWebRequest(string message) =>
        Has(message, "webde", "internette", "internet", "web aramasi", "google", "arastir", "guncel trend",
            "son trend", "trendleri", "kaynak bul");

    private static bool IsSavedRequest(string text) =>
        Has(text, "kombinlerim", "kombinlerimi", "kayitli kombin", "mevcut kombin",
            "eski kombin", "kaydettigim kombin", "hazir kombin", "kombinler arasindan");

    private static bool IsSelection(string text) =>
        Has(text, "sec", "oner", "uygun", "hangisi", "hangisini", "giyeyim", "giymeliyim", "giymek", "yakisan", "en iyi", "ne giy");

    public static string? CatalogCategory(string message)
    {
        if (Has(message, "kombin", "kombinler", "kaydet") || IsSelection(message)) return null;
        var groups = new (string Group, string[] Terms)[]
        {
            ("ayakkabi", ["ayakkabi", "botlar", "cizme", "sneaker"]),
            ("ust giyim", ["ust giyim", "tisort", "gomlek", "kazak", "ustler"]),
            ("alt giyim", ["alt giyim", "pantolon", "sort", "etek", "altlar"]),
            ("dis giyim", ["dis giyim", "mont", "kaban", "ceket"]),
            ("aksesuar", ["aksesuar", "kemer", "sapka", "canta"])
        };
        bool list = Has(message, "goster", "listele", "neler", "hangi", "kac", "say", "var", "gor", "tum", "butun", "sahip oldugum");
        if (!list) return null;
        var matching = groups.Where(g => Has(message, g.Terms)).ToList();
        if (matching.Count == 1) return matching[0].Group;
        if (Has(message, "gardirob", "kiyafet", "kiyafetler", "elbiseler") && matching.Count == 0) return "*";
        return null;
    }

    private static string CategoryLabel(string category) => category switch
    {
        "ayakkabi" => "Ayakkabı", "ust giyim" => "Üst Giyim", "alt giyim" => "Alt Giyim",
        "dis giyim" => "Dış Giyim", "aksesuar" => "Aksesuar", _ => "Tüm gardırop"
    };

    private static bool WantsOutfit(string text) => Has(text, "kombin", "giy", "oner", "degistir", "baska", "farkli", "olsun", "toplanti", "dugun", "mulakat",
        "pantolon", "gomlek", "ayakkabi", "mont", "ceket", "stil");

    private static bool IsSmallTalk(string message)
    {
        string s = Norm(message).Trim(' ', '!', '.', '?');
        return s is "merhaba" or "selam" or "selamlar" or "nasilsin" or "naber" or "hey" or "tesekkurler" or "tesekkur ederim" or "sag ol";
    }

    public async Task<StyleChatResponse> ReplyAsync(int userId, StyleChatRequest request, CancellationToken ct)
    {
        var wardrobe = await wardrobeService.AllOwnedPiecesAsync(userId, ct);
        var warnings = new List<string>();
        // Yalnız gerçek sahipliğe ait geçmiş kimlikleri kullanılır. İstemci geçmişi sahte olabilir.
        var owns = wardrobe.Select(p => p.Id).ToHashSet();
        var history = request.History.Select(t => new StyleChatTurn
        {
            Role = t.Role, Text = t.Text, Intent = t.Intent,
            ItemIds = t.ItemIds.Where(owns.Contains).ToList()
        }).ToList();
        string message = request.Message.Trim();
        // Açık listeleme ve kaydetme talepleri modelin tahminine bırakılmaz.
        var category = CatalogCategory(message);
        if (category is not null)
        {
            var items = wardrobe.Where(p => category == "*" || StyleRecommendationRules.Group(p) == category).ToList();
            return new("catalog", items.Count == 0 ? $"{CategoryLabel(category)} kategorisinde henüz kayıt yok."
                : $"{CategoryLabel(category)}: gardırobunda {items.Count} parça var. Tümü aşağıda.", "catalog", items, null, [], []);
        }
        if (Has(message, "kaydet", "kombinlerime ekle", "kombinime ekle", "kombini ekle"))
        {
            var previous = history.LastOrDefault(t => t.Role == "assistant" && (t.Intent is "outfit" or "save"));
            var selected = previous?.ItemIds.Select(id => wardrobe.FirstOrDefault(p => p.Id == id))
                .OfType<StylePiece>().ToList() ?? [];
            return selected.Count >= 2
                ? new("local", "Bu kombini aşağıdaki düğmeden adlandırıp doğrudan Kombinlerim'e kaydedebilirsin.", "save", selected, null, [], [])
                : new("local", "Önce bir kombin önermemi iste; ardından kaydetme düğmesini kullanabilirsin.", "advice", [], null, [], []);
        }

        var context = ResolveContext(message, history);
        var priorUsers = history.Where(t => t.Role == "user").Select(t => t.Text).Reverse().ToList();
        bool weatherRequested = IsWeatherRequest(message) ||
            (priorUsers.Any(IsWeatherRequest) && (WantsOutfit(message) || FindCity(message) is not null));
        string? city = weatherRequested && !IsSmallTalk(message)
            ? FindCity(message) ?? priorUsers.Select(FindCity).FirstOrDefault(c => c is not null) : null;
        StyleWeather? weather = null;
        int? forecastDay = ForecastDay(message);
        if (forecastDay is null && weatherRequested && !Has(message, "simdi", "su an", "anlik"))
            forecastDay = priorUsers.Select(ForecastDay).FirstOrDefault(d => d is not null);
        bool unsupportedDate = forecastDay is null && Has(message, "haftaya", "gelecek hafta", "gelecek ay", "hafta sonu", "pazartesi", "sali", "carsamba", "persembe", "cuma", "cumartesi", "pazar");
        if (city is not null && unsupportedDate)
            warnings.Add("Belirli günler için bugün, yarın veya öbür gün ifadelerinden birini kullan. Bu tarih için hava verisi alınmadı.");
        if (city is not null && !unsupportedDate)
        {
            var lookup = await external.GetWeatherAsync(city, ct, forecastDay);
            weather = lookup.Weather;
            if (lookup.Warning is not null) warnings.Add(lookup.Warning);
        }
        bool explicitWeather = Has(message, "hava", "sicaklik", "derece", "yagmur", "yagis", "ruzgar");
        if (explicitWeather && city is null && context.Climate is null && !IsWebRequest(message))
            return new("local", "Hangi şehir için hava durumuna bakayım? Şehir adını yazabilirsin (örn. Ankara).", "advice", [], null, [], warnings);
        bool weatherOnly = explicitWeather && !WantsOutfit(message) && !IsSavedRequest(message);
        if (weatherOnly && city is not null)
        {
            string weatherReply = weather is null ? "Hava verisini şu anda alamadım. Daha sonra tekrar deneyebilirsin."
                : weather.Date is not null && weather.MinC is double min && weather.MaxC is double max
                    ? $"{weather.Location} için {weather.Date} tahmini: {min:0.#}–{max:0.#} °C. {weather.Condition}. Yağış olasılığı %{weather.RainProbability}."
                    : $"{weather.Location} için anlık sıcaklık {weather.TemperatureC:0.#} °C." + (weather.Condition is null ? "" : $" {weather.Condition}.");
            return new("weather", weatherReply, "advice", [], weather, [], warnings);
        }
        if (IsWebRequest(message))
        {
            if (!request.AllowExternalAi)
                return new("local", "Canlı web araştırması için AI'yi açıp onay vermelisin. Sonra isteğini tekrar gönder.", "advice", [], weather, [], warnings);
            var searched = await external.SearchWebAsync(message, ct);
            if (searched.Warning is not null) warnings.Add(searched.Warning);
            return new(searched.Reply is null ? "local" : "web",
                searched.Reply ?? "Web araştırması tamamlanamadı. Tekrar deneyebilirsin.", "web", [], weather, [], warnings,
                Citations: searched.Citations);
        }

        string climate = context.Climate ?? StyleRecommendationRules.Climate(new() { Prompt = message }, weather);
        if (IsSavedRequest(message) || (history.LastOrDefault(t => t.Role == "assistant")?.Intent == "saved"
            && (IsSelection(message) || ExplicitOccasion(message) is not null || ExplicitClimate(message) is not null)))
        {
            var saved = await wardrobeService.SavedOutfitsAsync(userId, ct);
            if (saved.Count == 0)
                return new("catalog", "Henüz kayıtlı kombin yok. Önce yeni bir kombin oluşturup kaydedebilirsin.", "saved", [], weather, [], warnings);
            if (!IsSelection(message) && ExplicitOccasion(message) is null && ExplicitClimate(message) is null)
                return new("catalog", $"Kombinlerim'de {saved.Count} kayıtlı kombinin var.", "saved", [], weather, [], warnings, saved);
            var available = saved.Where(o => o.Items.Count >= 2).ToList();
            if (available.Count == 0)
                return new("catalog", "Kayıtlı kombinlerinde yeterli kıyafet kalmamış.", "saved", [], weather, [], warnings, saved);
            var pickedSaved = available.OrderByDescending(o => StyleRecommendationRules.OutfitScore(o, message, context.Occasion, climate))
                .ThenByDescending(o => o.Id).First();
            return new("local", $"Kayıtlı kombinlerinden {pickedSaved.Name} seçtim. {StyleRecommendationRules.OccasionLabel(context.Occasion)} stiline ve {StyleRecommendationRules.ClimateLabel(climate).ToLowerInvariant()} hava bağlamına göre kıyafet etiketlerini karşılaştırdım.",
                "saved", [], weather, StyleRecommendationRules.Missing(pickedSaved.Items, climate), warnings, [pickedSaved]);
        }
        if (request.AllowExternalAi)
        {
            var aiWardrobe = wardrobe.Take(120).ToList();
            if (wardrobe.Count > 120) warnings.Add("AI önerisi en yeni 120 parçayı değerlendirir. Listelemeler tüm gardırobu gösterir.");
            var answer = await external.ChatAsync(aiWardrobe, message, history,
                context.Occasion, climate, weather?.TemperatureC, ct, weather);
            if (answer.Warning is not null) warnings.Add(answer.Warning);
            if (answer.Reply is not null && answer.Ids is not null)
            {
                var pieces = answer.Intent == "outfit"
                    ? StyleRecommendationRules.ValidateAiIds(answer.Ids, wardrobe, climate)
                    : ValidateAdviceIds(answer.Ids, wardrobe);
                if (pieces is not null)
                    return new("ai", answer.Reply, answer.Intent ?? "advice", pieces, weather,
                        answer.Intent == "outfit" ? StyleRecommendationRules.Missing(pieces, climate) : [], warnings);
                warnings.Add("AI kıyafet seçimi geçersiz veya eksik olduğu için yerel asistan yanıtladı.");
            }
        }

        // Yerel kurallar da konuşma içinde doğal biçimde yanıt verir, ancak açık uçlu model değildir.
        if (IsSmallTalk(message))
        {
            var answer = Has(message, "tesekkur", "sag")
                ? "Rica ederim! İstersen başka bir ortam veya mevsim için de kombin hazırlayabilirim."
                : "Merhaba! Bugün ne giymek istediğini ya da nereye gideceğini anlat, gardırobundaki parçalardan yardımcı olayım.";
            return new("local", answer, "advice", [], null, [], warnings);
        }
        if (weatherRequested && city is null && context.Climate is null &&
            Has(message, "hava", "sicaklik", "derece"))
            return new("local", "Hangi şehir için öneri istiyorsun? Şehir adını mesaj olarak yazabilirsin.",
                "advice", [], null, [], warnings);
        bool continuing = history.Count > 0 && (ExplicitOccasion(message) is not null ||
            ExplicitClimate(message) is not null || FindCity(message) is not null ||
            Has(message, "daha", "peki", "baska", "farkli", "degistir"));
        if (!WantsOutfit(message) && !continuing && ExplicitOccasion(message) is null && ExplicitClimate(message) is null)
        {
            string answer = Has(message, "renk", "uyum")
                ? "Siyah, beyaz, gri, bej ve lacivert gibi nötr renkleri bir ana renkle eşleştirebilirsin. İstersen istediğin rengi yaz ve bir kombin iste."
                : "Yerel modda gardırobundan etkinlik, mevsim, tarz ve renge göre kıyafet seçebiliyorum. Örneğin 'Sıcak havada günlük bir kombin öner' yazabilirsin.";
            return new("local", answer, "advice", [], weather, [], warnings);
        }

        if (wardrobe.Count == 0)
            return new("local", "Henüz gardırobunda kıyafet yok. Gardırobum sayfasından birkaç parça eklediğinde sana gerçek kıyafetlerinden kombin önerebilirim.",
                "advice", [], weather, [], warnings);

        // Alternatif talebi varsa aynı kategoride başka uygun aday değerlendir; tek parçayı kaybetme.
        IReadOnlyList<StylePiece> candidates = wardrobe;
        var previousIds = history.LastOrDefault(t => t.Role == "assistant")?.ItemIds ?? [];
        if (Has(message, "baska", "farkli", "degistir", "alternatif") && previousIds.Count > 0)
            candidates = wardrobe.Where(p => !previousIds.Contains(p.Id) ||
                !wardrobe.Any(other => StyleRecommendationRules.Group(other) == StyleRecommendationRules.Group(p) &&
                    !previousIds.Contains(other.Id))).ToList();

        // Son mesajın açık renk isteği önce gelir; örtük bağlam önceki kullanıcı mesajlarında kalabilir.
        string contextText = message + " " + string.Join(" ", priorUsers);
        var picked = StyleRecommendationRules.Recommend(candidates, contextText, context.Occasion, climate);
        var missing = StyleRecommendationRules.Missing(picked, climate);
        string styleLabel = StyleRecommendationRules.OccasionLabel(context.Occasion).ToLowerInvariant();
        string climateLabel = StyleRecommendationRules.ClimateLabel(climate).ToLowerInvariant();
        string reply = $"{char.ToUpperInvariant(styleLabel[0])}{styleLabel[1..]} tarzda ve {climateLabel} hava için " +
            $"gardırobundan {picked.Count} parça seçtim. ";
        reply += $"Önerim: {string.Join(", ", picked.Select(p => p.Name))}.";
        if (missing.Count > 0) reply += " Bazı temel kategoriler eksik; bu nedenle tam kombin olmayabilir.";
        if (reply.Length > 1800) reply = reply[..1799] + "…";
        return new("local", reply, "outfit", picked, weather, missing, warnings);
    }

    public static List<StylePiece>? ValidateAdviceIds(IReadOnlyList<int> ids, IReadOnlyList<StylePiece> wardrobe)
    {
        var owned = wardrobe.ToDictionary(p => p.Id);
        if (ids.Count > 5 || ids.Distinct().Count() != ids.Count || ids.Any(id => !owned.ContainsKey(id))) return null;
        return ids.Select(id => owned[id]).ToList();
    }
}
