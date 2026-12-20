using DigitalGardrop.Web.Data;
using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Infrastructure;
using Microsoft.EntityFrameworkCore.Migrations;
using System.Net.Http.Headers;
using DigitalGardrop.Web.Services;
using DigitalGardrop.Web.ViewModels;
using Microsoft.Extensions.Configuration;
using Microsoft.Extensions.Logging.Abstractions;
using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.RegularExpressions;

var baseUri = new Uri(args[0]);
var suffix = Guid.NewGuid().ToString("N")[..10];
using var a = Client();
using var b = Client();
const string password = "Test1234Aa";

HttpClient Client() => new(new HttpClientHandler { CookieContainer = new CookieContainer(), AllowAutoRedirect = false }) { BaseAddress = baseUri, Timeout = TimeSpan.FromSeconds(20) };
void Expect(HttpResponseMessage r, HttpStatusCode status, string title)
{
    if (r.StatusCode != status) throw new Exception($"{title}: {(int)r.StatusCode} (beklenen {(int)status})");
    Console.WriteLine($"OK: {title} ({(int)status})");
}
async Task<string> FormToken(HttpClient c, string url)
{
    using var r = await c.GetAsync(url);
    Expect(r, HttpStatusCode.OK, $"Form {url}");
    string html = await r.Content.ReadAsStringAsync();
    foreach (Match input in Regex.Matches(html, @"<input\b[^>]*>", RegexOptions.IgnoreCase))
    {
        if (!Regex.IsMatch(input.Value, "name=[\"']__RequestVerificationToken[\"']", RegexOptions.IgnoreCase)) continue;
        var token = Regex.Match(input.Value, "value=[\"']([^\"']+)[\"']", RegexOptions.IgnoreCase);
        if (token.Success) return WebUtility.HtmlDecode(token.Groups[1].Value);
    }
    throw new Exception("Form güvenlik anahtarı bulunamadı: " + url);
}
async Task<HttpResponseMessage> PostForm(HttpClient c, string url, string token, params (string Key, string Value)[] fields)
{
    using var content = new FormUrlEncodedContent(fields.Select(x => new KeyValuePair<string,string>(x.Key, x.Value)).Append(new("__RequestVerificationToken", token)));
    return await c.PostAsync(url, content);
}
async Task Register(HttpClient c, string email)
{
    var token = await FormToken(c, "/Account/Register");
    using var registered = await PostForm(c, "/Account/Register", token, ("DisplayName", "Arsiv Test"), ("Email", email), ("Password", password), ("ConfirmPassword", password));
    Expect(registered, HttpStatusCode.Redirect, "Yeni test hesabı");
    token = await FormToken(c, "/Account/Login");
    using var logged = await PostForm(c, "/Account/Login", token, ("Email", email), ("Password", password));
    Expect(logged, HttpStatusCode.Redirect, "Giriş");
}
async Task<string> ApiToken(HttpClient c)
{
    using var response = await c.GetAsync("/api/clothingitems/antiforgery-token");
    Expect(response, HttpStatusCode.OK, "API antiforgery");
    using var json = JsonDocument.Parse(await response.Content.ReadAsStringAsync());
    return json.RootElement.GetProperty("requestToken").GetString()!;
}
async Task<int> AddClothing(HttpClient c, string name, int category, string season = "Kış", string style = "Günlük", string color = "Siyah")
{
    var token = await ApiToken(c);
    using var request = new HttpRequestMessage(HttpMethod.Post, "/api/clothingitems");
    request.Headers.Add("RequestVerificationToken", token);
    request.Content = JsonContent.Create(new { name, categoryId = category, color, season, style, imageUrl = (string?)null });
    using var response = await c.SendAsync(request);
    Expect(response, HttpStatusCode.Created, "Kıyafet ekleme");
    using var list = await c.GetAsync("/api/clothingitems");
    Expect(list, HttpStatusCode.OK, "Kıyafet listesi");
    using var json = JsonDocument.Parse(await list.Content.ReadAsStringAsync());
    return json.RootElement.EnumerateArray().Single(x => x.GetProperty("name").GetString() == name).GetProperty("id").GetInt32();
}
void Check(bool condition, string title)
{
    if (!condition) throw new Exception(title);
    Console.WriteLine("OK: " + title);
}


const string path = "/api/styleassistant/conversations";
async Task<HttpResponseMessage> Send(HttpClient c, HttpMethod method, string url, object? data = null, bool token = true)
{
    using var request = new HttpRequestMessage(method, url);
    if (token) request.Headers.Add("RequestVerificationToken", await ApiToken(c));
    if (data is not null) request.Content = JsonContent.Create(data);
    return await c.SendAsync(request);
}
async Task<JsonElement> Get(HttpClient c, string url)
{
    using var r = await c.GetAsync(url);
    Expect(r, HttpStatusCode.OK, url);
    return (await r.Content.ReadFromJsonAsync<JsonElement>()).Clone();
}
using (var sql = new ApplicationDbContext(new DbContextOptionsBuilder<ApplicationDbContext>()
    .UseSqlServer("Server=localhost;Database=DigitalGardropDB;Integrated Security=true;TrustServerCertificate=true").Options))
{
    Check(!sql.Database.HasPendingModelChanges(), "SQL Server: model migration ile uyumlu");
    var migration = sql.GetService<IMigrator>().GenerateScript("20261219195333_AddPrivateTryOnResults", "20261220140400_AddStyleConversationArchive");
    Check(migration.Contains("CREATE TABLE [StyleConversations]") && migration.Contains("REFERENCES [Users]"), "SQL Server: arşiv migration SQL'i doğru");
}
// Eski SQLite şemasını benzet: arşiv tablosu olmadan yükselt, verileri koru.
string temp = Path.Combine(Path.GetTempPath(), $"dg-chat-migration-{Guid.NewGuid():N}");
Directory.CreateDirectory(temp);
try
{
    string dbPath = Path.Combine(temp, "legacy.db");
    using var sqlite = new ApplicationDbContext(new DbContextOptionsBuilder<ApplicationDbContext>().UseSqlite($"Data Source={dbPath};Pooling=False").Options);
    sqlite.Database.EnsureCreated();
    int categories = sqlite.Categories.Count();
    sqlite.Database.ExecuteSqlRaw("DROP TABLE StyleConversations");
    SqliteStyleConversationUpgrade.Apply(sqlite);
    Check(sqlite.StyleConversations.Count() == 0 && sqlite.Categories.Count() == categories, "SQLite: eski veriler korundu");
    Check(Directory.GetFiles(temp, "*.chat-backup-*.db").Length == 1, "SQLite: yükseltmeden önce yedek");
    SqliteStyleConversationUpgrade.Apply(sqlite);
    Check(Directory.GetFiles(temp, "*.chat-backup-*.db").Length == 1, "SQLite: tekrar başlatma idempotent");
}
finally { Directory.Delete(temp, true); }

using(var r = await a.GetAsync("/")) {
    Expect(r,HttpStatusCode.Redirect,"Oturumsuz ana sayfa");
    Check(r.Headers.Location?.ToString() == "/Account/Login", "Ana sayfa girişe yönlenir");
}
using(var r = await a.GetAsync(path)) Expect(r,HttpStatusCode.Unauthorized,"Oturumsuz arşiv engeli");
var email = $"arsiv-a-{suffix}@example.com";
await Register(a, email);
await Register(b, $"arsiv-b-{suffix}@example.com");
using(var r = await a.GetAsync("/")) {
    Expect(r, HttpStatusCode.Redirect, "Oturumlu ana sayfa");
    Check(r.Headers.Location?.ToString() is "/ClothingItems" or "/ClothingItems/Index", "Ana sayfa gardıroba yönlenir");
}
using(var r = await a.GetAsync("/ClothingItems")) {
    Expect(r,HttpStatusCode.OK,"Gardırop görünümü");
    string html = await r.Content.ReadAsStringAsync();
    Check(html.Contains("id=\"dgNavigation\"") && !html.Contains("id=\"mainNavbar\""), "Sağ açılır menü etkin");
    Check(!html.Contains("/SocialModeration"), "Normal kullanıcıya yönetici bağlantısı gösterilmez");
}
using(var r = await a.GetAsync("/StyleAssistant")) {
    Expect(r,HttpStatusCode.OK,"Stil asistanı");
    Check((await r.Content.ReadAsStringAsync()).Contains("id=\"styleArchive\""), "Sohbet arşivi görünümü");
}
int shirt = await AddClothing(a,"Arşiv Gömlek " + suffix,1);
int pants = await AddClothing(a,"Arşiv Pantolon " + suffix,2);
await AddClothing(b,"Yabancı " + suffix,1);
using(var r = await Send(a,HttpMethod.Post,path,new { message="Günlük bir kombin öner",allowExternalAi=false }, token:false)) Expect(r,HttpStatusCode.BadRequest,"CSRF engeli");
using(var r = await Send(a,HttpMethod.Post,path,new { message="  ",allowExternalAi=false })) Expect(r,HttpStatusCode.BadRequest,"Boş mesaj engeli");
string id;
using(var r = await Send(a,HttpMethod.Post,path,new { message="Günlük bir kombin öner",allowExternalAi=false })) {
    Expect(r,HttpStatusCode.Created,"Yeni sohbet ve ilk yanıt");
    var result=await r.Content.ReadFromJsonAsync<JsonElement>();
    id=result.GetProperty("conversation").GetProperty("id").GetString()!;
    var items=result.GetProperty("answer").GetProperty("items").EnumerateArray().Select(x=>x.GetProperty("id").GetInt32()).ToArray();
    Check(items.Contains(shirt) && items.Contains(pants), "Öneri kendi gardırobundan");
}
using(var r = await Send(a,HttpMethod.Post,path+"/"+id+"/messages",new { message="Kombinlerime ekle",allowExternalAi=false })) {
    Expect(r,HttpStatusCode.OK,"Saklanan sohbeti sürdür");
    var result=await r.Content.ReadFromJsonAsync<JsonElement>();
    Check(result.GetProperty("answer").GetProperty("intent").GetString()=="save", "Sunucudaki önceki konuşma bağlamı korundu");
}
var detail=await Get(a,path+"/"+id);
Check(detail.GetProperty("exchanges").GetArrayLength()==2, "İki mesaj ve iki yanıt arşivlendi");
Check((await Get(a,path)).GetArrayLength()==1, "Kendi arşiv listesi");
Check((await Get(b,path)).GetArrayLength()==0, "Diğer kullanıcıya ait kayıtlar listelenmez");
using(var r=await b.GetAsync(path+"/"+id)) Expect(r,HttpStatusCode.NotFound,"Yabancı sohbet okuma engeli");
using(var r=await Send(b,HttpMethod.Post,path+"/"+id+"/messages",new{message="Selam"})) Expect(r,HttpStatusCode.NotFound,"Yabancı sohbet sürdürme engeli");
using(var r=await Send(b,HttpMethod.Put,path+"/"+id,new{title="Yabancı"})) Expect(r,HttpStatusCode.NotFound,"Yabancı sohbet adlandırma engeli");
using(var r=await Send(b,HttpMethod.Delete,path+"/"+id)) Expect(r,HttpStatusCode.NotFound,"Yabancı sohbet silme engeli");
using(var r=await Send(a,HttpMethod.Put,path+"/"+id,new{title="Kış kombini"})) Expect(r,HttpStatusCode.OK,"Sohbet adını düzenle");
Check((await Get(a,path+"/"+id)).GetProperty("title").GetString()=="Kış kombini","Ad kalıcı olarak değişti");
using var again=Client();
var loginToken=await FormToken(again,"/Account/Login");
using(var r=await PostForm(again,"/Account/Login",loginToken,("Email",email),("Password",password))) Expect(r,HttpStatusCode.Redirect,"Yeni oturum");
Check((await Get(again,path+"/"+id)).GetProperty("exchanges").GetArrayLength()==2,"Yeni oturumda arşiv kalıcı");
using(var r=await Send(a,HttpMethod.Delete,path+"/"+id,token:false)) Expect(r,HttpStatusCode.BadRequest,"Silme CSRF engeli");
using(var r=await Send(a,HttpMethod.Delete,path+"/"+id)) Expect(r,HttpStatusCode.NoContent,"Kendi sohbetini silme");
using(var r=await again.GetAsync(path+"/"+id)) Expect(r,HttpStatusCode.NotFound,"Silinen sohbet yeniden açılmaz");
Check((await Get(a,path)).GetArrayLength()==0,"Arşivden kaldırıldı");

Console.WriteLine("ARAYÜZ VE SOHBET ARŞİVİ TESTLERİ BAŞARILI");
