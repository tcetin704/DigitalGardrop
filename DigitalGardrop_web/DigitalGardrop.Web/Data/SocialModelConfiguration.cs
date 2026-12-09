using DigitalGardrop.Web.Models;
using Microsoft.EntityFrameworkCore;
namespace DigitalGardrop.Web.Data;
public static class SocialModelConfiguration
{
    public static void Configure(ModelBuilder m)
    {
        m.Entity<Post>(e => {
            e.ToTable("Posts"); e.HasKey(x => x.Id);
            e.Property(x => x.Text).HasMaxLength(1000).IsRequired();
            e.HasOne(x => x.Author).WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Outfit).WithMany().HasForeignKey(x => x.OutfitId).OnDelete(DeleteBehavior.Cascade);
            e.HasIndex(x => new { x.IsPublic, x.CreatedAt, x.Id });
        });
        m.Entity<Comment>(e => {
            e.ToTable("Comments"); e.HasKey(x => x.Id);
            e.Property(x => x.Text).HasMaxLength(500).IsRequired();
            e.HasOne(x => x.Author).WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Post).WithMany(x => x.Comments).HasForeignKey(x => x.PostId).OnDelete(DeleteBehavior.Cascade);
        });
        m.Entity<Like>(e => {
            e.ToTable("Likes"); e.HasKey(x => new { x.PostId, x.UserId });
            e.HasOne(x => x.Author).WithMany().HasForeignKey(x => x.UserId).OnDelete(DeleteBehavior.Restrict);
            e.HasOne(x => x.Post).WithMany(x => x.Likes).HasForeignKey(x => x.PostId).OnDelete(DeleteBehavior.Cascade);
        });
    }
}
