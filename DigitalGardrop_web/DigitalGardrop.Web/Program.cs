using System.Security.Claims;
using System.Threading.RateLimiting;
using Microsoft.AspNetCore.RateLimiting;
using DigitalGardrop.Web.Data;
using DigitalGardrop.Web.Models;
using DigitalGardrop.Web.Services;
using Microsoft.AspNetCore.Identity;
using Microsoft.EntityFrameworkCore;

var builder = WebApplication.CreateBuilder(args);

// MVC VE API
builder.Services.AddScoped<DigitalGardrop.Web.Services.SocialService>();
builder.Services.AddControllersWithViews();

// 8. HAFTA: Tek süreçte sınırlı iş kuyruğu ve özel görsel çıktısı.
builder.Services.AddHttpClient("TryOn", c =>
{
    c.Timeout = TimeSpan.FromSeconds(240);
    c.MaxResponseContentBufferSize = 12 * 1024 * 1024;
}).ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false, UseCookies = false });
builder.Services.AddScoped<ITryOnProvider, TryOnProvider>();
builder.Services.AddSingleton<TryOnProfileStore>();
builder.Services.AddSingleton<TryOn3DService>();
builder.Services.AddHttpClient("TryOn3D", c =>
{
    c.Timeout = TimeSpan.FromSeconds(45);
    c.MaxResponseContentBufferSize = 512 * 1024;
}).ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false, UseCookies = false });
builder.Logging.AddFilter("System.Net.Http.HttpClient.TryOn3DAssets", LogLevel.Warning);
builder.Services.AddHttpClient("TryOn3DAssets", c => c.Timeout = TimeSpan.FromSeconds(30))
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false, UseCookies = false });
builder.Services.AddSingleton<ClothingPhotoAiProcessor>();
builder.Services.AddSingleton<TryOnQueue>();
builder.Services.AddHostedService(sp => sp.GetRequiredService<TryOnQueue>());

// 7. HAFTA: Stil asistanı ve bağımsız zaman aşımı olan harici servisler.
builder.Services.AddScoped<StyleAssistantService>();
builder.Services.AddScoped<StyleChatService>();
builder.Services.AddScoped<StyleExternalServices>();
builder.Services.AddHttpClient("StyleAi", client =>
{
    client.Timeout = TimeSpan.FromSeconds(20);
    client.MaxResponseContentBufferSize = 256 * 1024;
})
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
builder.Services.AddHttpClient("StyleChatAi", client =>
{
    client.Timeout = TimeSpan.FromSeconds(38);
    client.MaxResponseContentBufferSize = 256 * 1024;
})
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
builder.Services.AddHttpClient("StyleWeb", client =>
{
    client.Timeout = TimeSpan.FromSeconds(50);
    client.MaxResponseContentBufferSize = 512 * 1024;
})
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
builder.Services.AddHttpClient("StyleWeather", client =>
{
    client.Timeout = TimeSpan.FromSeconds(5);
    client.MaxResponseContentBufferSize = 128 * 1024;
})
    .ConfigurePrimaryHttpMessageHandler(() => new HttpClientHandler { AllowAutoRedirect = false });
builder.Services.AddRateLimiter(options =>
{
    options.RejectionStatusCode = StatusCodes.Status429TooManyRequests;
    options.AddPolicy("tryon", context => RateLimitPartition.GetFixedWindowLimiter(
        context.User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "anonymous",
        _ => new FixedWindowRateLimiterOptions { PermitLimit = 6, Window = TimeSpan.FromMinutes(5), QueueLimit = 0 }));
    options.AddPolicy("style-assistant", context =>
        RateLimitPartition.GetFixedWindowLimiter(
            context.User.FindFirstValue(ClaimTypes.NameIdentifier) ?? "anonymous",
            _ => new FixedWindowRateLimiterOptions
            {
                PermitLimit = 12, Window = TimeSpan.FromMinutes(1),
                QueueLimit = 0, AutoReplenishment = true
            }));
    options.OnRejected = async (context, ct) =>
    {
        await context.HttpContext.Response.WriteAsync(context.HttpContext.Request.Path.StartsWithSegments("/api/tryon")
            ? "Deneme sınırına ulaştın. Beş dakika sonra tekrar dene."
            : "Çok fazla öneri istendi. Bir dakika sonra tekrar dene.", ct);
    };
});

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

    // 6. HAFTA: Gercek kullanimda (Development disi) oturum cerezi
    // yalnizca HTTPS uzerinden gonderilir. Gelistirmede mobil emulator
    // http://localhost:5038 ile calisabilsin diye istege gore ayarlanir.
    options.Cookie.SecurePolicy =
        builder.Environment.IsDevelopment()
            ? CookieSecurePolicy.SameAsRequest
            : CookieSecurePolicy.Always;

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
    DigitalGardrop.Web.Services.SqliteOutfitUpgrade.Apply(db);
    DigitalGardrop.Web.Services.SqliteSocialUpgrade.Apply(db);
    SqliteTryOnUpgrade.Apply(db);
    SqliteStyleConversationUpgrade.Apply(db);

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

// 6. HAFTA: GELISTIRME ICIN ISTEGE BAGLI YONETICI HESABI
// Yonetici ekranlarini (web /Admin, mobil Yonetim sekmesi) denemek icin.
// Yalnizca Development ortaminda ve ayar verilmisse calisir; sifre koda
// yazilmaz. Ornek (Mac/Linux terminal):
//   SeedAdmin__Email=admin@dijitalgardirop.com SeedAdmin__Password=Admin1234 \
//   Database__Provider=Sqlite dotnet run --launch-profile http
if (app.Environment.IsDevelopment())
{
    var seedEmail = builder.Configuration["SeedAdmin:Email"];
    var seedPassword = builder.Configuration["SeedAdmin:Password"];

    if (!string.IsNullOrWhiteSpace(seedEmail) &&
        !string.IsNullOrWhiteSpace(seedPassword))
    {
        using var scope = app.Services.CreateScope();

        var roleManager = scope.ServiceProvider
            .GetRequiredService<RoleManager<IdentityRole<int>>>();
        var userManager = scope.ServiceProvider
            .GetRequiredService<UserManager<AppUser>>();

        if (!await roleManager.RoleExistsAsync("Admin"))
            await roleManager.CreateAsync(new IdentityRole<int>("Admin"));

        var admin = await userManager.FindByEmailAsync(seedEmail);

        if (admin == null)
        {
            admin = new AppUser
            {
                UserName = seedEmail,
                Email = seedEmail,
                DisplayName = "Yönetici",
                Role = "Admin",
                EmailConfirmed = true
            };

            var created = await userManager.CreateAsync(admin, seedPassword);

            if (!created.Succeeded)
            {
                throw new InvalidOperationException(
                    "Yonetici hesabi olusturulamadi: " +
                    string.Join(", ", created.Errors.Select(e => e.Description))
                );
            }
        }

        if (!await userManager.IsInRoleAsync(admin, "Admin"))
            await userManager.AddToRoleAsync(admin, "Admin");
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
app.UseRateLimiter();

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
