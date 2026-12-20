using System.ComponentModel.DataAnnotations;

namespace DigitalGardrop.Web.ViewModels;

public sealed record StyleConversationSummary(Guid Id, string Title, DateTime UpdatedAt);
public sealed record StyleConversationExchange(string Message, StyleChatResponse Answer, DateTime CreatedAt);
public sealed record StyleConversationDetail(Guid Id, string Title, DateTime UpdatedAt, IReadOnlyList<StyleConversationExchange> Exchanges);

public sealed class StyleConversationMessageRequest
{
    [Required, StringLength(1000)]
    public string Message { get; set; } = "";
    public bool AllowExternalAi { get; set; }
}

public sealed class StyleConversationRenameRequest
{
    [Required, StringLength(80)]
    public string Title { get; set; } = "";
}
