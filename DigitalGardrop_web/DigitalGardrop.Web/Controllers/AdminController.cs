using DigitalGardrop.Web.Data;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers;

[Authorize(Roles = "Admin")]
public class AdminController : Controller
{
    private readonly ApplicationDbContext _db;

    public AdminController(ApplicationDbContext db)
    {
        _db = db;
    }

    public async Task<IActionResult> Index(int? userId)
    {
        // KULLANICILARI GETIR
        var userData = await _db.Users
            .AsNoTracking()
            .OrderBy(u => u.DisplayName)
            .Select(u => new
            {
                u.Id,
                u.DisplayName,
                u.Email,
                ClothingCount = u.ClothingItems.Count
            })
            .ToListAsync();

        // IDENTITY ROLLERINI GETIR
        var roleData = await (
            from ur in _db.UserRoles.AsNoTracking()
            join r in _db.Roles.AsNoTracking()
                on ur.RoleId equals r.Id
            select new
            {
                ur.UserId,
                RoleName = r.Name
            }
        ).ToListAsync();

        var rolesByUser = roleData.ToLookup(
            r => r.UserId,
            r => r.RoleName
        );

        // KULLANICILARI IDENTITY ROLLERIYLE BIRLESTIR
        var users = userData.Select(u =>
            new AdminUserRow(
                u.Id,
                u.DisplayName,
                u.Email,
                rolesByUser.Contains(u.Id)
                    ? string.Join(", ", rolesByUser[u.Id])
                    : "Rol atanmamış",
                u.ClothingCount
            )
        ).ToList();

        // KIYAFETLERI GETIR
        var query = _db.ClothingItems.AsNoTracking();

        // KULLANICIYA GORE FILTRELE
        if (userId.HasValue)
        {
            query = query.Where(
                k => k.UserId == userId.Value
            );
        }

        var clothes = await query
            .OrderBy(k => k.Name)
            .Select(k => new AdminClothingRow(
                k.Id,
                k.Name,
                k.Owner == null
                    ? "Sahipsiz"
                    : k.Owner.DisplayName,
                k.CategoryEntity == null
                    ? k.Category
                    : k.CategoryEntity.Name
            ))
            .ToListAsync();

        // YONETICI PANELI ISTATISTIKLERI
        var model = new AdminDashboardViewModel
        {
            TotalUsers = users.Count,
            TotalCategories =
                await _db.Categories.CountAsync(),
            TotalClothes =
                await _db.ClothingItems.CountAsync(),
            Users = users,
            Clothes = clothes,
            SelectedUserId = userId
        };

        return View(model);
    }

    // ADMIN YETKILENDIRME TESTI
    [HttpGet]
    public IActionResult Test()
    {
        return Content(
            "Admin yetkilendirme testi başarılı."
        );
    }
}

public record AdminUserRow(
    int Id,
    string? DisplayName,
    string? Email,
    string? Role,
    int ClothingCount
);

public record AdminClothingRow(
    int Id,
    string? Name,
    string? Owner,
    string? Category
);

public class AdminDashboardViewModel
{
    public int TotalUsers { get; set; }
    public int TotalCategories { get; set; }
    public int TotalClothes { get; set; }
    public int? SelectedUserId { get; set; }

    public List<AdminUserRow> Users { get; set; } = new();
    public List<AdminClothingRow> Clothes { get; set; } = new();
}