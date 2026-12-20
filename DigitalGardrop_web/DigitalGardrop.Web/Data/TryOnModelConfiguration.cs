using DigitalGardrop.Web.Models;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Data;

public static class TryOnModelConfiguration
{
    public static void Configure(ModelBuilder builder)
    {
        var t = builder.Entity<TryOnResult>();
        t.Property(x => x.Status).HasConversion<string>().HasMaxLength(16);
        t.Property(x => x.Title).HasMaxLength(80);
        t.Property(x => x.Error).HasMaxLength(300);
        t.Property(x => x.ResultImageUrl).HasMaxLength(120);
        t.HasIndex(x => new { x.UserId, x.CreatedAt });
        t.HasOne<AppUser>().WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Restrict);
        t.HasOne<ClothingItem>().WithMany().HasForeignKey(x => x.ClothingItemId).OnDelete(DeleteBehavior.Cascade);
        t.HasOne<Outfit>().WithMany().HasForeignKey(x => x.OutfitId).OnDelete(DeleteBehavior.Cascade);
        t.ToTable("TryOnResults", table => table.HasCheckConstraint("CK_TryOn_Source",
            "(ClothingItemId IS NULL AND OutfitId IS NOT NULL) OR (ClothingItemId IS NOT NULL AND OutfitId IS NULL)"));
    }
}
