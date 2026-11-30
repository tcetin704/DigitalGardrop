using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);

// MVC VE API
builder.Services.AddControllersWithViews();

// SWAGGER
builder.Services.AddEndpointsApiExplorer();
builder.Services.AddSwaggerGen();

// VERITABANI SECIMI
var databaseProvider =
    builder.Configuration["Database:Provider"] ?? "SqlServer";

bool useSqlite = databaseProvider.Equals(
    "Sqlite",
    StringComparison.OrdinalIgnoreCase
);

if (useSqlite)
{
    // SQLITE DOSYA YOLU
    var databasePath =
        builder.Configuration["Database:SqlitePath"]
        ?? Path.Combine(
            builder.Environment.ContentRootPath,
            "digitalgardrop_mac.db"
        );

    builder.Services.AddDbContext<ApplicationDbContext>(
        options => options.UseSqlite(
            $"Data Source={databasePath}"
        )
    );
}
else
{
    // SQL SERVER BAGLANTISI
    var connectionString =
        builder.Configuration.GetConnectionString(
            "DefaultConnection"
        )
        ?? throw new InvalidOperationException(
            "DefaultConnection bağlantı dizesi bulunamadı."
        );

    builder.Services.AddDbContext<ApplicationDbContext>(
        options => options.UseSqlServer(connectionString)
    );
}

// ASP.NET CORE IDENTITY
builder.Services
    .AddIdentity<AppUser, IdentityRole<int>>(options =>
    {
        // PAROLA GUVENLIGI
        options.Password.RequiredLength = 8;
        options.Password.RequireDigit = true;
        options.Password.RequireLowercase = true;
        options.Password.RequireUppercase = true;
        options.Password.RequireNonAlphanumeric = false;

        // KULLANICI AYARLARI
        options.User.RequireUniqueEmail = true;
        options.User.AllowedUserNameCharacters = string.Empty;

        // HESAP KILITLEME
        options.Lockout.AllowedForNewUsers = true;
        options.Lockout.MaxFailedAccessAttempts = 5;
        options.Lockout.DefaultLockoutTimeSpan =
            TimeSpan.FromMinutes(5);

        // E-POSTA ONAYI
        options.SignIn.RequireConfirmedEmail = false;
    })
    .AddEntityFrameworkStores<ApplicationDbContext>()
    .AddClaimsPrincipalFactory<AppUserClaimsPrincipalFactory>()
    .AddDefaultTokenProviders();

// IDENTITY COOKIE AYARLARI
builder.Services.ConfigureApplicationCookie(options =>
{
    options.LoginPath = "/Account/Login";
    options.AccessDeniedPath = "/Account/AccessDenied";

    options.Cookie.Name = "DigitalGardrop.Identity";
    options.Cookie.HttpOnly = true;
    options.Cookie.SameSite = SameSiteMode.Lax;

    options.Cookie.SecurePolicy =
        CookieSecurePolicy.SameAsRequest;

    options.ExpireTimeSpan = TimeSpan.FromMinutes(60);
    options.SlidingExpiration = true;

    // MOBIL API: GIRIS YAPILMAMISSA 401
    options.Events.OnRedirectToLogin = context =>
    {
        if (context.Request.Path.StartsWithSegments("/api"))
        {
            context.Response.StatusCode = 401;
        }
        else
        {
            context.Response.Redirect(context.RedirectUri);
        }

        return Task.CompletedTask;
    };

    // MOBIL API: YETKI YOKSA 403
    options.Events.OnRedirectToAccessDenied = context =>
    {
        if (context.Request.Path.StartsWithSegments("/api"))
        {
            context.Response.StatusCode = 403;
        }
        else
        {
            context.Response.Redirect(context.RedirectUri);
        }

        return Task.CompletedTask;
    };
});

// YETKILENDIRME
builder.Services.AddAuthorization();

var app = builder.Build();

// SQLITE GELISTIRME VERITABANI
if (useSqlite && app.Environment.IsDevelopment())
{
    using var scope = app.Services.CreateScope();

    var db = scope.ServiceProvider
        .GetRequiredService<ApplicationDbContext>();

    // YENI SQLITE VERITABANINI OLUSTUR
    db.Database.EnsureCreated();
    SqliteIdentityUpgrade.Apply(db);

    // IDENTITY ROLLERINI OLUSTUR
    var roleManager = scope.ServiceProvider
        .GetRequiredService<RoleManager<IdentityRole<int>>>();

    foreach (var role in new[] { "User", "Admin" })
    {
        if (!await roleManager.RoleExistsAsync(role))
        {
            var result = await roleManager.CreateAsync(
                new IdentityRole<int>(role)
            );

            if (!result.Succeeded)
            {
                throw new InvalidOperationException(
                    $"Identity rolu olusturulamadi: {role}"
                );
            }
        }
    }
}

// HATA YONETIMI
if (!app.Environment.IsDevelopment())
{
    app.UseExceptionHandler("/Home/Error");
    app.UseHsts();
}

// SWAGGER
if (app.Environment.IsDevelopment())
{
    app.UseSwagger();
    app.UseSwaggerUI();
}

// HTTPS
app.UseHttpsRedirection();

// STATIK DOSYALAR VE YUKLENEN FOTOGRAFLAR
app.UseStaticFiles();

// ROUTING
app.UseRouting();

// IDENTITY KIMLIK DOGRULAMA
app.UseAuthentication();

// ROL TABANLI YETKILENDIRME
app.UseAuthorization();

// STATIK DOSYA ENDPOINTLERI
app.MapStaticAssets();

// API ROUTING
app.MapControllers();

// MVC ROUTING
app.MapControllerRoute(
    name: "default",
    pattern: "{controller=Home}/{action=Index}/{id?}"
)
.WithStaticAssets();

app.Run();