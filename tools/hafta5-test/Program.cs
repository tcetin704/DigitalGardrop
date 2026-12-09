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
    using var registered = await PostForm(c, "/Account/Register", token, ("DisplayName", "Hafta5 Test"), ("Email", email), ("Password", password), ("ConfirmPassword", password));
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
async Task<int> AddClothing(HttpClient c, string name, int category)
{
    var token = await ApiToken(c);
    using var request = new HttpRequestMessage(HttpMethod.Post, "/api/clothingitems");
    request.Headers.Add("RequestVerificationToken", token);
    request.Content = JsonContent.Create(new { name, categoryId = category, color = "Siyah", season = "Kış", style = "Günlük", imageUrl = (string?)null });
    using var response = await c.SendAsync(request);
    Expect(response, HttpStatusCode.Created, "Kıyafet ekleme");
    using var list = await c.GetAsync("/api/clothingitems");
    Expect(list, HttpStatusCode.OK, "Kıyafet listesi");
    using var json = JsonDocument.Parse(await list.Content.ReadAsStringAsync());
    return json.RootElement.EnumerateArray().Single(x => x.GetProperty("name").GetString() == name).GetProperty("id").GetInt32();
}
async Task<HttpResponseMessage> SaveOutfit(HttpClient c, string url, string token, string name, params int[] ids)
{
    var fields = new List<(string,string)> { ("Name", name), ("Description", "Otomatik test") };
    fields.AddRange(ids.Select(x => ("SelectedIds", x.ToString())));
    return await PostForm(c, url, token, fields.ToArray());
}
async Task CheckText(HttpResponseMessage response, string text, string title)
{
    var html = WebUtility.HtmlDecode(await response.Content.ReadAsStringAsync());
    if (!html.Contains(text, StringComparison.OrdinalIgnoreCase)) throw new Exception(title + ": beklenen metin bulunamadı: " + text);
    Console.WriteLine("OK: " + title);
}
async Task CheckStatus(HttpClient c, string path, HttpStatusCode status, string title)
{
    using var r = await c.GetAsync(path); Expect(r, status, title);
}

await CheckStatus(a, "/Outfits", HttpStatusCode.Redirect, "Oturumsuz erişim engeli");
await Register(a, $"hafta5a{suffix}@example.com");
await Register(b, $"hafta5b{suffix}@example.com");
var a1 = await AddClothing(a, "Test Ceket " + suffix, 1);
var a2 = await AddClothing(a, "Test Pantolon " + suffix, 2);
var a3 = await AddClothing(a, "Test Gomlek " + suffix, 1);
var b1 = await AddClothing(b, "Test B Parca " + suffix, 1);
var tokenA = await FormToken(a, "/Outfits/Create");
using (var r = await SaveOutfit(a, "/Outfits/Create", tokenA, "Bos kombin"))
{
    Expect(r, HttpStatusCode.OK, "Boş seçim reddedildi"); await CheckText(r, "En az 2", "Boş seçim mesajı");
}
using (var r = await SaveOutfit(a, "/Outfits/Create", tokenA, "Tekrar kombin", a1, a1))
{
    Expect(r, HttpStatusCode.OK, "Tekrarlı seçim reddedildi"); await CheckText(r, "birden fazla seçilemez", "Tekrar mesajı");
}
using (var r = await SaveOutfit(a, "/Outfits/Create", tokenA, "Yabanci kombin", a1, b1))
{
    Expect(r, HttpStatusCode.OK, "Başkasının kıyafeti reddedildi"); await CheckText(r, "size ait değil", "Sahiplik mesajı");
}
using (var r = await SaveOutfit(a, "/Outfits/Create", tokenA, "Silinmis kombin", a1, int.MaxValue))
{
    Expect(r, HttpStatusCode.OK, "Olmayan kıyafet reddedildi"); await CheckText(r, "silinmiş", "Olmayan kayıt mesajı");
}
using (var r = await SaveOutfit(a, "/Outfits/Create", tokenA, "x", a1, a2))
{
    Expect(r, HttpStatusCode.OK, "Geçersiz kombin adı reddedildi"); await CheckText(r, "en az 3", "Ad mesajı");
}
string detail;
using (var r = await SaveOutfit(a, "/Outfits/Create", tokenA, "Test kombin " + suffix, a1, a2))
{
    Expect(r, HttpStatusCode.Redirect, "Kombin oluşturuldu");
    detail = r.Headers.Location?.OriginalString ?? throw new Exception("Detay adresi yok");
}
int id = int.Parse(detail.TrimEnd('/').Split('/').Last());
using (var r = await a.GetAsync(detail)) { Expect(r, HttpStatusCode.OK, "Kombin detayı"); await CheckText(r, "Test Pantolon " + suffix, "İkinci parça"); }
using (var r = await a.GetAsync("/Outfits")) { Expect(r, HttpStatusCode.OK, "Kombin listesi"); await CheckText(r, "Test kombin " + suffix, "Kendi kombinini görme"); }
using (var r = await b.GetAsync("/Outfits")) { Expect(r, HttpStatusCode.OK, "Diğer kullanıcının listesi"); if (WebUtility.HtmlDecode(await r.Content.ReadAsStringAsync()).Contains("Test kombin " + suffix)) throw new Exception("Sahiplik ihlali"); }
await CheckStatus(b, $"/Outfits/Details/{id}", HttpStatusCode.NotFound, "Yabancı detay engeli");
await CheckStatus(b, $"/Outfits/Edit/{id}", HttpStatusCode.NotFound, "Yabancı düzenleme engeli");
await CheckStatus(b, $"/Outfits/Delete/{id}", HttpStatusCode.NotFound, "Yabancı silme engeli");
var tokenB = await FormToken(b, "/Outfits/Create");
using (var r = await SaveOutfit(b, $"/Outfits/Edit/{id}", tokenB, "Sahte kombin", b1, a1)) Expect(r, HttpStatusCode.NotFound, "Yabancı POST düzenleme engeli");
using (var r = await PostForm(b, $"/Outfits/Delete/{id}", tokenB)) Expect(r, HttpStatusCode.NotFound, "Yabancı POST silme engeli");
var editToken = await FormToken(a, $"/Outfits/Edit/{id}");
using (var r = await SaveOutfit(a, $"/Outfits/Edit/{id}", editToken, "Guncel kombin " + suffix, a1, a3)) Expect(r, HttpStatusCode.Redirect, "Kombin güncellendi");
using (var r = await a.GetAsync(detail)) { Expect(r, HttpStatusCode.OK, "Güncel detay"); await CheckText(r, "Test Gomlek " + suffix, "Yeni parça"); if (WebUtility.HtmlDecode(await r.Content.ReadAsStringAsync()).Contains("Test Pantolon " + suffix)) throw new Exception("Eski bağlantı silinmedi"); }
using (var request = new HttpRequestMessage(HttpMethod.Delete, $"/api/clothingitems/{a1}"))
{
    request.Headers.Add("RequestVerificationToken", await ApiToken(a));
    using var r = await a.SendAsync(request); Expect(r, HttpStatusCode.NoContent, "Kombine bağlı kıyafet silindi");
}
using (var r = await a.GetAsync(detail)) { Expect(r, HttpStatusCode.OK, "Kombin korundu"); await CheckText(r, "bazı kıyafetler silinmiş", "Eksik parça uyarısı"); }
var deleteToken = await FormToken(a, $"/Outfits/Delete/{id}");
using (var r = await PostForm(a, $"/Outfits/Delete/{id}", deleteToken)) Expect(r, HttpStatusCode.Redirect, "Kombin silindi");
await CheckStatus(a, detail, HttpStatusCode.NotFound, "Silinen kombin bulunamıyor");
await CheckStatus(a, $"/api/clothingitems/{a3}", HttpStatusCode.OK, "Kıyafet korundu");
Console.WriteLine("HAFTA 5 HTTP TESTLERI BASARILI");
