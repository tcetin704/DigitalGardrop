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
        var users = await _db.Users
            .AsNoTracking()
            .OrderBy(u => u.DisplayName)
            .Select(u => new AdminUserRow(
                u.Id,
                u.DisplayName,
                u.Email,
                u.Role,
                u.ClothingItems.Count
            ))
            .ToListAsync();

        var query = _db.ClothingItems.AsNoTracking();

        if (userId.HasValue)
        {
            query = query.Where(k => k.UserId == userId.Value);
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

        var model = new AdminDashboardViewModel
        {
            TotalUsers = users.Count,
            TotalCategories = await _db.Categories.CountAsync(),
            TotalClothes = await _db.ClothingItems.CountAsync(),
            Users = users,
            Clothes = clothes,
            SelectedUserId = userId
        };

        return View(model);
    }

    [HttpGet]
    public IActionResult Test()
    {
        return Content(
            "Admin yetkilendirme testi basarili."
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