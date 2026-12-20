namespace DigitalGardrop.Web.Models;

// Özel ve kalıcı konuşma. Her kullanıcı yalnız kendi arşivine erişir.
// Mesaj ve sunucunun yapılandırılmış yanıtı bir çift olarak saklanır.
public sealed class StyleConversation
{
    public Guid Id { get; set; } = Guid.NewGuid();
    public int UserId { get; set; }
    public string Title { get; set; } = "Yeni sohbet";
    public DateTime CreatedAt { get; set; } = DateTime.UtcNow;
    public DateTime UpdatedAt { get; set; } = DateTime.UtcNow;
    public int Revision { get; set; }
    public string ExchangesJson { get; set; } = "[]";
}
