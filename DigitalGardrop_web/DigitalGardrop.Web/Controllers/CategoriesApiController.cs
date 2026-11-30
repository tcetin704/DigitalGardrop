using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.ViewModels;
using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;

namespace DigitalGardrop.Web.Controllers
{
    // 6. HAFTA (MOBIL): Kategori API'si.
    // Listeleme tum oturum acmis kullanicilara aciktir (kiyafet formu).
    // Ekleme, duzenleme ve silme yalnizca Admin rolune aciktir; yetkisiz
    // istekler Identity cerez ayari geregi 403 alir.
    [ApiController]
    [Route("api/categories")]
    [Authorize]
    public class CategoriesApiController : ControllerBase
    {
        private readonly ApplicationDbContext _context;

        public CategoriesApiController(ApplicationDbContext context)
        {
            _context = context;
        }

        // GET: /api/categories
        [HttpGet]
        public async Task<IActionResult> GetAll()
        {
            var categories = await _context.Categories
                .AsNoTracking()
                .OrderBy(c => c.Id)
                .Select(c => new
                {
                    c.Id,
                    c.Name,
                    ItemCount = c.ClothingItems.Count
                })
                .ToListAsync();

            return Ok(categories);
        }

        // POST: /api/categories
        [HttpPost]
        [Authorize(Roles = "Admin")]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Create(
            [FromBody] CategoryApiRequest model)
        {
            string name = model.Name.Trim();

            if (await NameExistsAsync(name, excludeId: null))
                return DuplicateName(model);

            var category = new ClothingCategory { Name = name };

            _context.Categories.Add(category);
            await _context.SaveChangesAsync();

            return CreatedAtAction(
                nameof(GetAll),
                null,
                new { category.Id, category.Name, ItemCount = 0 }
            );
        }

        // PUT: /api/categories/5
        [HttpPut("{id:int}")]
        [Authorize(Roles = "Admin")]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Update(
            int id,
            [FromBody] CategoryApiRequest model)
        {
            var category = await _context.Categories
                .FirstOrDefaultAsync(c => c.Id == id);

            if (category == null)
                return NotFound();

            string name = model.Name.Trim();

            if (await NameExistsAsync(name, excludeId: id))
                return DuplicateName(model);

            category.Name = name;

            // ClothingItems tablosu kategori adini da tutar; ad degisince
            // ilgili kiyafetlerde de guncellenir.
            var items = await _context.ClothingItems
                .Where(item => item.CategoryId == id)
                .ToListAsync();

            foreach (var item in items)
                item.Category = name;

            await _context.SaveChangesAsync();

            return NoContent();
        }

        // DELETE: /api/categories/5
        [HttpDelete("{id:int}")]
        [Authorize(Roles = "Admin")]
        [ValidateAntiForgeryToken]
        public async Task<IActionResult> Delete(int id)
        {
            var category = await _context.Categories
                .FirstOrDefaultAsync(c => c.Id == id);

            if (category == null)
                return NotFound();

            // Iliski DeleteBehavior.Restrict: kiyafeti olan kategori silinemez.
            bool hasItems = await _context.ClothingItems
                .AnyAsync(item => item.CategoryId == id);

            if (hasItems)
            {
                return Problem(
                    title: "Kategori silinemedi.",
                    detail: "Bu kategoride kıyafet bulunduğu için silinemez.",
                    statusCode: StatusCodes.Status409Conflict
                );
            }

            _context.Categories.Remove(category);
            await _context.SaveChangesAsync();

            return NoContent();
        }

        private Task<bool> NameExistsAsync(string name, int? excludeId)
        {
            string lowered = name.ToLower();

            return _context.Categories.AnyAsync(
                c => c.Name.ToLower() == lowered &&
                     (excludeId == null || c.Id != excludeId)
            );
        }

        private IActionResult DuplicateName(CategoryApiRequest model)
        {
            ModelState.AddModelError(
                nameof(model.Name),
                "Bu adda bir kategori zaten var."
            );

            return ValidationProblem(ModelState);
        }
    }
}
