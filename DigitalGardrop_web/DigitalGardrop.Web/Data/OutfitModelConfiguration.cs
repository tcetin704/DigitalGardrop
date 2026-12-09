using DigitalGardrop.Web.Models;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Data;

public static class OutfitModelConfiguration
{
    public static void Configure(ModelBuilder modelBuilder)
    {
        modelBuilder.Entity<Outfit>(entity =>
        {
            entity.ToTable("Outfits");
            entity.HasKey(x => x.Id);
            entity.Property(x => x.Name).IsRequired().HasMaxLength(80);
            entity.Property(x => x.Description).HasMaxLength(500);
            entity.Property(x => x.CreatedAt).IsRequired();
            entity.HasOne(x => x.Owner).WithMany()
                .HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Restrict);
        });
        modelBuilder.Entity<OutfitItem>(entity =>
        {
            entity.ToTable("OutfitItems");
            // Bilesik anahtar ayni kiyafetin ayni kombinde tekrarini engeller.
            entity.HasKey(x => new { x.OutfitId, x.ClothingItemId });
            entity.HasOne(x => x.Outfit).WithMany(x => x.Items)
                .HasForeignKey(x => x.OutfitId).OnDelete(DeleteBehavior.Cascade);
            // Kiyafet silinirse sadece kombin baglantisi silinir.
            entity.HasOne(x => x.ClothingItem).WithMany()
                .HasForeignKey(x => x.ClothingItemId).OnDelete(DeleteBehavior.Cascade);
        });
    }
}
