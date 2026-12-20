using SkiaSharp;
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
    using var registered = await PostForm(c, "/Account/Register", token, ("DisplayName", "Hafta7 Test"), ("Email", email), ("Password", password), ("ConfirmPassword", password));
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

byte[] Photo()
{
    using var bitmap = new SKBitmap(64, 64);
    bitmap.Erase(SKColors.LightBlue);
    using var image = bitmap.Encode(SKEncodedImageFormat.Jpeg, 85);
    return image.ToArray();
}
async Task<HttpResponseMessage> Send(HttpClient c, HttpMethod method, string path, HttpContent? content = null, bool token = true)
{
    using var req = new HttpRequestMessage(method, path) { Content = content };
    if(token) req.Headers.Add("RequestVerificationToken", await ApiToken(c));
    return await c.SendAsync(req);
}
MultipartFormDataContent File(string field, byte[] bytes)
{
    var form = new MultipartFormDataContent();
    var image = new ByteArrayContent(bytes);
    image.Headers.ContentType = new MediaTypeHeaderValue("image/jpeg");
    form.Add(image, field, "photo.jpg");
    return form;
}
async Task<JsonElement> Json(HttpClient c, string path)
{
    using var r = await c.GetAsync(path);
    Expect(r, HttpStatusCode.OK, path);
    return (await r.Content.ReadFromJsonAsync<JsonElement>()).Clone();
}
async Task<HttpResponseMessage> Start(HttpClient c, int id, bool consent, byte[]? bytes = null, bool outfit = false)
{
    var form = File("photo", bytes ?? Photo());
    form.Add(new StringContent(id.ToString()), outfit ? "outfitId" : "clothingItemId");
    form.Add(new StringContent(consent ? "true" : "false"), "consent");
    return await Send(c, HttpMethod.Post, "/api/tryon", form);
}
using(var r = await a.GetAsync("/api/tryon")) Expect(r,HttpStatusCode.Unauthorized,"Oturumsuz deneme engeli");
await Register(a, $"hafta8a{suffix}@example.com");
await Register(b, $"hafta8b{suffix}@example.com");
int shirt = await AddClothing(a,"Test Gömlek "+suffix,1);
int pants = await AddClothing(a,"Test Pantolon "+suffix,2);
int foreign = await AddClothing(b,"Yabancı "+suffix,1);
foreach(int id in new[]{shirt,pants})
    using(var r = await Send(a,HttpMethod.Post,$"/api/clothingitems/{id}/image",File("file",Photo()))) Expect(r,HttpStatusCode.OK,"Fotoğraf yükleme");
using(var r=await Send(a,HttpMethod.Post,"/api/outfits",JsonContent.Create(new{name="Test Kombin",itemIds=new[]{shirt,foreign}}))) Expect(r,HttpStatusCode.BadRequest,"Yabancı kıyafet reddedildi");
int outfit;
using(var r=await Send(a,HttpMethod.Post,"/api/outfits",JsonContent.Create(new{name="Test Kombin",itemIds=new[]{shirt,pants}})))
{
    Expect(r,HttpStatusCode.Created,"API kombin oluşturma"); outfit=(await r.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetInt32();
}
using(var r=await a.GetAsync("/Outfits/Details/"+outfit))
{
    Expect(r,HttpStatusCode.OK,"MVC aynı kombini okur");
    Check((await r.Content.ReadAsStringAsync()).Contains("Test Kombin"),"Kombin başlığı eşleşiyor");
}
using(var r=await b.GetAsync("/api/outfits/"+outfit)) Expect(r,HttpStatusCode.NotFound,"Yabancı kombin erişimi engelli");
// 10 parçalık kombin, 11 parçalık limit aşımı ve eksik fotoğraf nedenini doğrula.
var many = new List<int> { shirt, pants };
for(int i=3;i<=10;i++)
{
    int id = await AddClothing(a,"Test Parça "+i+" "+suffix,1);
    many.Add(id);
    using var r = await Send(a,HttpMethod.Post,$"/api/clothingitems/{id}/image",File("file",Photo()));
    Expect(r,HttpStatusCode.OK,"Ek parça fotoğrafı");
}
int missing = await AddClothing(a,"Fotoğrafsız Test "+suffix,3);
async Task<int> MakeOutfit(string name, IEnumerable<int> ids)
{
    using var r = await Send(a,HttpMethod.Post,"/api/outfits",JsonContent.Create(new{name,itemIds=ids.ToArray()}));
    Expect(r,HttpStatusCode.Created,name);
    return (await r.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetInt32();
}
int large = await MakeOutfit("On parçalı kombin",many);
int tooLarge = await MakeOutfit("On bir parçalı kombin",many.Append(missing));
int incomplete = await MakeOutfit("Eksik fotoğraflı kombin",new[]{shirt,missing});
var catalog=await Json(a,"/api/tryon/catalog");
Check(!catalog.GetProperty("configured").GetBoolean(),"Gerçek sağlayıcı kapalı");
Check(catalog.GetProperty("maxPieces").GetInt32()==10,"Yeni katalog üst sınırı");
JsonElement Choice(int id) => catalog.GetProperty("outfits").EnumerateArray().Single(x=>x.GetProperty("id").GetInt32()==id);
Check(Choice(outfit).GetProperty("available").GetBoolean(),"İki parçalık kombin seçilebilir");
Check(Choice(large).GetProperty("available").GetBoolean(),"10 parçalı kombin seçilebilir");
Check(!Choice(tooLarge).GetProperty("available").GetBoolean() && Choice(tooLarge).GetProperty("unavailableReason").GetString()!.Contains("11 parça"),"11 parçanın reddedilme nedeni");
Check(!Choice(incomplete).GetProperty("available").GetBoolean() && Choice(incomplete).GetProperty("unavailableReason").GetString()!.Contains("Fotoğrafsız Test"),"Eksik fotoğraflı parça adı listelenir");
using(var r=await Start(a,tooLarge,true,outfit:true))
{
    Expect(r,HttpStatusCode.BadRequest,"11 parçalı deneme engeli");
    var error = await r.Content.ReadFromJsonAsync<JsonElement>();
    Check(error.GetProperty("errors").GetProperty("tryOn")[0].GetString()!.Contains("11 parça"),"Limit hatası ayrıntılı");
}
using(var r=await Start(a,incomplete,true,outfit:true))
{
    Expect(r,HttpStatusCode.BadRequest,"Fotoğrafı eksik kombin engeli");
    var error = await r.Content.ReadFromJsonAsync<JsonElement>();
    Check(error.GetProperty("errors").GetProperty("tryOn")[0].GetString()!.Contains("Fotoğrafsız Test"),"İstekte hatalı parçanın ismi");
}
using(var r=await Start(a,shirt,false)) Expect(r,HttpStatusCode.BadRequest,"Onaysız istek engeli");
using(var r=await Start(a,foreign,true)) Expect(r,HttpStatusCode.NotFound,"Yabancı deneme engeli");
using(var r=await Start(a,shirt,true,[1,2,3])) Expect(r,HttpStatusCode.BadRequest,"Bozuk fotoğraf engeli");
string job;
using(var r=await Start(a,large,true,outfit:true))
{
    Expect(r,HttpStatusCode.Accepted,"10 parçalı deneme sıraya alındı"); job=(await r.Content.ReadFromJsonAsync<JsonElement>()).GetProperty("id").GetString()!;
}
JsonElement status=default;
for(int i=0;i<30;i++)
{
    status=await Json(a,"/api/tryon/"+job);
    if(status.GetProperty("status").GetString()=="Failed")break;
    await Task.Delay(300);
}
Check(status.GetProperty("status").GetString()=="Failed","Sağlayıcı kapalıyken kontrollü hata");
Check(status.GetProperty("resultImageUrl").ValueKind==JsonValueKind.Null,"Sahte görsel üretilmedi");
using(var r=await b.GetAsync("/api/tryon/"+job)) Expect(r,HttpStatusCode.NotFound,"Başkasının deneme kaydı engelli");
using(var r=await b.GetAsync("/api/tryon/"+job+"/image")) Expect(r,HttpStatusCode.NotFound,"Başkasının özel görseli engelli");
using(var r=await Send(b,HttpMethod.Delete,"/api/tryon/"+job)) Expect(r,HttpStatusCode.NotFound,"Başkasının denemesi silinemez");
using(var r=await Send(a,HttpMethod.Delete,"/api/tryon/"+job)) Expect(r,HttpStatusCode.NoContent,"Kendi denemesini siler");
using(var r=await a.GetAsync("/api/tryon/"+job)) Expect(r,HttpStatusCode.NotFound,"Silinen sonuç yok");
Console.WriteLine("HAFTA 8 HTTP TESTLERİ BAŞARILI");
