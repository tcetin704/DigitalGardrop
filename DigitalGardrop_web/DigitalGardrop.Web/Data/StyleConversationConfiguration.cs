using DigitalGardrop.Web.Models;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Data;

public static class StyleConversationConfiguration
{
    public static void Configure(ModelBuilder builder)
    {
        var entity = builder.Entity<StyleConversation>();
        entity.ToTable("StyleConversations");
        entity.Property(x => x.Title).HasMaxLength(80);
        entity.Property(x => x.Revision).IsConcurrencyToken();
        entity.HasIndex(x => new { x.UserId, x.UpdatedAt });
        entity.HasOne<AppUser>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Cascade);
    }
}
