using System.ComponentModel.DataAnnotations;

namespace DigitalGardrop.Web.ViewModels;

public sealed class StyleAssistantRequest
{
    [Required(ErrorMessage = "Ne için kombin istediğini yaz.")]
    [StringLength(500, MinimumLength = 3, ErrorMessage = "Talep 3–500 karakter olmalıdır.")]
    [Display(Name = "Stil talebin")]
    public string Prompt { get; set; } = "";

    [RegularExpression("^(auto|casual|formal|sport)$", ErrorMessage = "Geçerli bir stil bağlamı seç.")]
    public string Occasion { get; set; } = "auto";

    [RegularExpression("^(auto|warm|mild|cold)$", ErrorMessage = "Geçerli bir hava bağlamı seç.")]
    public string Climate { get; set; } = "auto";

    [StringLength(80, MinimumLength = 2, ErrorMessage = "Şehir adı 2–80 karakter olmalıdır.")]
    [Display(Name = "Şehir (isteğe bağlı)")]
    public string? City { get; set; }

    [MaxLength(30, ErrorMessage = "En fazla 30 kıyafet seçilebilir.")]
    public List<int> SelectedIds { get; set; } = new();

    public bool AllowExternalAi { get; set; }
}

// EF varlıklarını ve kullanıcı kimliğini dışarı açmadan kullanılan DTO.
public sealed record StylePiece(int Id, string Name, string Category, string Color,
    string Season, string Style, string? ImageUrl);

public sealed record StyleWeather(string Location, double TemperatureC,
    string? Date = null, double? MinC = null, double? MaxC = null,
    int? RainProbability = null, string? Condition = null);

public sealed record StyleSavedOutfit(int Id, string Name, IReadOnlyList<StylePiece> Items);
public sealed record StyleWebCitation(int Start, int End, string Url, string Title);

public sealed class StyleSaveOutfitRequest
{
    [Required, StringLength(80, MinimumLength = 3)]
    public string Name { get; set; } = "";
    [Required, MinLength(2), MaxLength(30)]
    public List<int> ItemIds { get; set; } = new();
}

public sealed record StyleSuggestion(string Source, string Message, string Occasion,
    string Climate, StyleWeather? Weather, IReadOnlyList<StylePiece> Items,
    IReadOnlyList<string> MissingCategories, IReadOnlyList<string> Warnings);

public sealed class StyleAssistantPage
{
    public StyleAssistantRequest Request { get; set; } = new();
    public List<StylePiece> Choices { get; set; } = new();
    public StyleSuggestion? Result { get; set; }
    public bool HasMore { get; set; }
    public bool AiConfigured { get; set; }
}

// Sohbet istemcisi seçim/filtre alanları göndermez. Arşivsiz istemciler son dört turu gönderebilir; web arşivinde sunucu geçmişi kullanılır.
public sealed class StyleChatTurn
{
    [Required]
    [RegularExpression("^(user|assistant)$")]
    public string Role { get; set; } = "";

    [Required]
    [StringLength(1800)]
    public string Text { get; set; } = "";

    [RegularExpression("^(outfit|advice|catalog|saved|web|save)?$")]
    public string? Intent { get; set; }

    [MaxLength(5)]
    public List<int> ItemIds { get; set; } = new();
}

public sealed class StyleChatRequest : IValidatableObject
{
    [Required(ErrorMessage = "Mesajını yaz.")]
    [StringLength(1000, ErrorMessage = "Mesaj en fazla 1000 karakter olabilir.")]
    public string Message { get; set; } = "";

    [MaxLength(8, ErrorMessage = "En fazla dört önceki sohbet turu kullanılabilir.")]
    public List<StyleChatTurn> History { get; set; } = new();

    public bool AllowExternalAi { get; set; }

    public IEnumerable<ValidationResult> Validate(ValidationContext validationContext)
    {
        if (History is null || History.Count > 8 || History.Count % 2 != 0)
        {
            yield return new("Sohbet geçmişi geçersiz.", [nameof(History)]);
            yield break;
        }

        for (int i = 0; i < History.Count; i++)
        {
            var turn = History[i];
            if (turn is null || turn.Role != (i % 2 == 0 ? "user" : "assistant") ||
                string.IsNullOrWhiteSpace(turn.Text) || turn.Text.Length > 1800 ||
                turn.ItemIds is null || turn.ItemIds.Count > 5 ||
                turn.ItemIds.Any(id => id <= 0) || turn.ItemIds.Distinct().Count() != turn.ItemIds.Count ||
                (turn.Role == "user" && turn.ItemIds.Count != 0))
            {
                yield return new("Sohbet geçmişi geçersiz.", [nameof(History)]);
                yield break;
            }
        }
    }
}

public sealed record StyleChatResponse(string Source, string Message, string Intent,
    IReadOnlyList<StylePiece> Items, StyleWeather? Weather,
    IReadOnlyList<string> MissingCategories, IReadOnlyList<string> Warnings,
    IReadOnlyList<StyleSavedOutfit>? SavedOutfits = null,
    IReadOnlyList<StyleWebCitation>? Citations = null);
