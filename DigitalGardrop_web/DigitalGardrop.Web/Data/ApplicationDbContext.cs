using DigitalGardrop.Web.Models;
using Microsoft.AspNetCore.Identity;
using Microsoft.AspNetCore.Identity.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Data
{
    public class ApplicationDbContext
        : IdentityDbContext<AppUser, IdentityRole<int>, int>
    {
        public ApplicationDbContext(
            DbContextOptions<ApplicationDbContext> options)
            : base(options)
        {
        }

        public DbSet<ClothingItem> ClothingItems
            => Set<ClothingItem>();

        public DbSet<ClothingCategory> Categories
            => Set<ClothingCategory>();

        public DbSet<Outfit> Outfits => Set<Outfit>();

        public DbSet<OutfitItem> OutfitItems => Set<OutfitItem>();
        public DbSet<TryOnResult> TryOnResults => Set<TryOnResult>();
        public DbSet<StyleConversation> StyleConversations => Set<StyleConversation>();

        public DbSet<DigitalGardrop.Web.Models.Post> Posts => Set<DigitalGardrop.Web.Models.Post>();
        public DbSet<DigitalGardrop.Web.Models.Comment> Comments => Set<DigitalGardrop.Web.Models.Comment>();
        public DbSet<DigitalGardrop.Web.Models.Like> Likes => Set<DigitalGardrop.Web.Models.Like>();

        protected override void OnModelCreating(
            ModelBuilder modelBuilder)
        {
            base.OnModelCreating(modelBuilder);
            OutfitModelConfiguration.Configure(modelBuilder);
            SocialModelConfiguration.Configure(modelBuilder);
            TryOnModelConfiguration.Configure(modelBuilder);
            StyleConversationConfiguration.Configure(modelBuilder);

            // Mevcut Users tablosunu koru.
            modelBuilder.Entity<AppUser>()
                .ToTable("Users");

            // Benzersiz kategori isimleri.
            modelBuilder.Entity<ClothingCategory>()
                .HasIndex(c => c.Name)
                .IsUnique();

            // Benzersiz e-posta adresleri.
            modelBuilder.Entity<AppUser>()
                .HasIndex(u => u.Email)
                .IsUnique();

            // Kategori - Kıyafet ilişkisi (1:N)
            modelBuilder.Entity<ClothingItem>()
                .HasOne(k => k.CategoryEntity)
                .WithMany(c => c.ClothingItems)
                .HasForeignKey(k => k.CategoryId)
                .OnDelete(DeleteBehavior.Restrict);

            // Kullanıcı - Kıyafet ilişkisi (1:N)
            modelBuilder.Entity<ClothingItem>()
                .HasOne(k => k.Owner)
                .WithMany(u => u.ClothingItems)
                .HasForeignKey(k => k.UserId)
                .OnDelete(DeleteBehavior.Restrict);

            // Başlangıç kategorileri
            modelBuilder.Entity<ClothingCategory>().HasData(
                new ClothingCategory
                {
                    Id = 1,
                    Name = "Üst Giyim"
                },
                new ClothingCategory
                {
                    Id = 2,
                    Name = "Alt Giyim"
                },
                new ClothingCategory
                {
                    Id = 3,
                    Name = "Ayakkabı"
                },
                new ClothingCategory
                {
                    Id = 4,
                    Name = "Dış Giyim"
                },
                new ClothingCategory
                {
                    Id = 5,
                    Name = "Aksesuar"
                }
            );

            // Başlangıç kıyafetleri
            modelBuilder.Entity<ClothingItem>().HasData(
                new ClothingItem
                {
                    Id = 1,
                    Name = "Siyah Basic Tişört",
                    Category = "Üst Giyim",
                    CategoryId = 1,
                    Color = "Siyah",
                    Season = "Yaz",
                    Style = "Günlük"
                },
                new ClothingItem
                {
                    Id = 2,
                    Name = "Mavi Kot Pantolon",
                    Category = "Alt Giyim",
                    CategoryId = 2,
                    Color = "Mavi",
                    Season = "Dört Mevsim",
                    Style = "Günlük"
                },
                new ClothingItem
                {
                    Id = 3,
                    Name = "Beyaz Spor Ayakkabı",
                    Category = "Ayakkabı",
                    CategoryId = 3,
                    Color = "Beyaz",
                    Season = "Dört Mevsim",
                    Style = "Spor"
                }
            );
        }
    }
}