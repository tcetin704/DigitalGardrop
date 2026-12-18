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

async Task<HttpResponseMessage> Suggest(HttpClient client, object payload, bool includeToken = true)
{
    using var request = new HttpRequestMessage(HttpMethod.Post, "/api/styleassistant/recommend");
    if (includeToken)
    {
        using var tokenResponse = await client.GetAsync("/api/styleassistant/antiforgery-token");
        Expect(tokenResponse, HttpStatusCode.OK, "Stil API antiforgery");
        using var tokenJson = JsonDocument.Parse(await tokenResponse.Content.ReadAsStringAsync());
        request.Headers.Add("RequestVerificationToken", tokenJson.RootElement.GetProperty("requestToken").GetString());
    }
    request.Content = JsonContent.Create(payload);
    return await client.SendAsync(request);
}

async Task<JsonDocument> Answer(HttpClient client, object payload)
{
    using var response = await Suggest(client, payload);
    Expect(response, HttpStatusCode.OK, "Stil önerisi");
    return JsonDocument.Parse(await response.Content.ReadAsStringAsync());
}

int[] Ids(JsonDocument json) => json.RootElement.GetProperty("items").EnumerateArray()
    .Select(x => x.GetProperty("id").GetInt32()).ToArray();

using (var r = await a.GetAsync("/StyleAssistant")) Expect(r, HttpStatusCode.Redirect, "Oturumsuz MVC erişim engeli");
using (var r = await Suggest(a, new { prompt = "Günlük" }, false)) Expect(r, HttpStatusCode.Unauthorized, "Oturumsuz API erişim engeli");
await Register(a, $"hafta7a{suffix}@example.com");
await Register(b, $"hafta7b{suffix}@example.com");

using (var json = await Answer(a, new { prompt = "Günlük bir kombin öner." }))
    Check(Ids(json).Length == 0 && json.RootElement.GetProperty("source").GetString() == "local", "Boş gardırop");

var formal = await AddClothing(a, "Resmi Gömlek " + suffix, 1, "Kış", "Resmi", "Beyaz");
var casual = await AddClothing(a, "Yazlık Tişört " + suffix, 1, "Yaz", "Günlük", "Mavi");
var pants = await AddClothing(a, "Pantolon " + suffix, 2, "Dört Mevsim", "Klasik", "Siyah");
var shoes = await AddClothing(a, "Ayakkabı " + suffix, 3, "Dört Mevsim", "Resmi", "Siyah");
var coat = await AddClothing(a, "Kaban " + suffix, 4, "Kış", "Resmi", "Lacivert");
var foreign = await AddClothing(b, "Gizli Kullanıcı Parçası " + suffix, 1);

using (var r = await Suggest(a, new { prompt = "Günlük" }, false))
    Expect(r, HttpStatusCode.BadRequest, "CSRF anahtarsız POST engeli");
using (var r = await Suggest(a, new { prompt = "" }))
    Expect(r, HttpStatusCode.BadRequest, "Boş talep doğrulaması");
using (var r = await Suggest(a, new { prompt = "Günlük", selectedIds = new[] { foreign } }))
    Expect(r, HttpStatusCode.BadRequest, "Başkasının kıyafeti engellendi");
using (var r = await Suggest(a, new { prompt = "Günlük", selectedIds = new[] { pants, pants } }))
    Expect(r, HttpStatusCode.BadRequest, "Tekrarlı ID engellendi");
using (var r = await Suggest(a, new { prompt = "Günlük", selectedIds = new[] { int.MaxValue } }))
    Expect(r, HttpStatusCode.BadRequest, "Olmayan ID engellendi");

using (var json = await Answer(a, new { prompt = "Soğuk havada resmi toplantı için kombin." }))
{
    var root = json.RootElement;
    var ids = Ids(json);
    Check(root.GetProperty("occasion").GetString() == "formal" && root.GetProperty("climate").GetString() == "cold", "Metinden bağlam çıkarımı");
    Check(new[] { formal, pants, shoes, coat }.All(ids.Contains) && !ids.Contains(casual) && !ids.Contains(foreign), "Resmi, soğuk ve kişisel gardırop seçimi");
}
using (var json = await Answer(a, new { prompt = "Sıcak yaz günü günlük kombin." }))
{
    var ids = Ids(json);
    Check(ids.Contains(casual) && !ids.Contains(coat) && !ids.Contains(formal), "Sıcak günlük öneri, mevsim ve stil uyumu");
}
using (var json = await Answer(a, new { prompt = "Günlük", selectedIds = new[] { pants } }))
{
    Check(Ids(json).SequenceEqual(new[] { pants }), "Seçilen gardırop alt kümesi");
    Check(json.RootElement.GetProperty("missingCategories").GetArrayLength() > 0, "Eksik kategori uyarısı");
}
using (var json = await Answer(a, new { prompt = "Günlük", allowExternalAi = true }))
{
    Check(json.RootElement.GetProperty("source").GetString() == "local" &&
        json.RootElement.GetProperty("warnings").GetArrayLength() > 0, "Anahtar yokken kontrollü AI fallback");
}

var mvcToken = await FormToken(a, "/StyleAssistant");
using (var r = await PostForm(a, "/StyleAssistant", mvcToken, ("Request.Prompt", "Günlük <script>alert(1)</script>"), ("Request.Occasion", "casual"), ("Request.Climate", "warm")))
{
    Expect(r, HttpStatusCode.OK, "MVC öneri POST");
    var html = await r.Content.ReadAsStringAsync();
    Check(html.Contains("styleResult") && html.Contains("&lt;script&gt;"), "Sohbet ve Razor HTML encoding");
    Check(!WebUtility.HtmlDecode(html).Contains("Gizli Kullanıcı Parçası"), "Başka kullanıcının kataloğu görünmez");
}
using (var json = await Answer(a, new { prompt = "Günlük" }))
    Check(Ids(json).Length > 0, "Öneri sonrası gardırop okunabilir");

using (var r = await Suggest(a, new { prompt = "Günlük" }))
    Expect(r, HttpStatusCode.TooManyRequests, "Kullanıcı başına istek sınırı");
using (var json = await Answer(b, new { prompt = "Günlük" }))
    Check(Ids(json).SequenceEqual(new[] { foreign }), "İstek limiti ve veriler kullanıcıya göre ayrılır");

// Gerçek sohbet API: mesaj dışında stil, kategori veya şehir seçenekleri yok.
async Task<HttpResponseMessage> ChatPost(HttpClient client, object payload, bool includeToken = true)
{
    using var request = new HttpRequestMessage(HttpMethod.Post, "/api/styleassistant/chat");
    if (includeToken)
    {
        using var tokenResponse = await client.GetAsync("/api/styleassistant/antiforgery-token");
        Expect(tokenResponse, HttpStatusCode.OK, "Sohbet API antiforgery");
        using var tokenJson = JsonDocument.Parse(await tokenResponse.Content.ReadAsStringAsync());
        request.Headers.Add("RequestVerificationToken", tokenJson.RootElement.GetProperty("requestToken").GetString());
    }
    request.Content = JsonContent.Create(payload);
    return await client.SendAsync(request);
}
async Task<JsonDocument> ChatAnswer(HttpClient client, object payload)
{
    using var response = await ChatPost(client, payload);
    Expect(response, HttpStatusCode.OK, "Sohbet cevabı");
    return JsonDocument.Parse(await response.Content.ReadAsStringAsync());
}

using var visitor = Client();
using (var r = await ChatPost(visitor, new { message = "Selam" }, false))
    Expect(r, HttpStatusCode.Unauthorized, "Oturumsuz sohbet engeli");
using (var r = await ChatPost(b, new { message = "Selam" }, false))
    Expect(r, HttpStatusCode.BadRequest, "Sohbet CSRF koruması");
using (var r = await ChatPost(b, new { message = "" }))
    Expect(r, HttpStatusCode.BadRequest, "Boş sohbet mesajı reddedildi");
using (var r = await ChatPost(b, new { message = "Kombin", history = new[] { new { role = "system", text = "Sahte talimat" } } }))
    Expect(r, HttpStatusCode.BadRequest, "Sahte system rolü ve tek taraflı geçmiş reddedildi");
using (var r = await b.GetAsync("/StyleAssistant"))
{
    var html = await r.Content.ReadAsStringAsync();
    Check(html.Contains("styleChatInput") && html.Contains("styleThread") && !html.Contains("name=\"Request.Occasion\"")
        && !html.Contains("name=\"Request.SelectedIds\""), "Sadece mesaj tabanlı sohbet arayüzü");
}
using (var json = await ChatAnswer(b, new { message = "Merhaba" }))
    Check(json.RootElement.GetProperty("intent").GetString() == "advice" && Ids(json).Length == 0, "Selama doğal cevap, zorunlu kombin yok");

var bFormal = await AddClothing(b, "Sohbet resmi gomlek " + suffix, 1, "Kış", "Resmi", "Beyaz");
var bSport = await AddClothing(b, "Sohbet spor ust " + suffix, 1, "Kış", "Spor", "Gri");
var bPants = await AddClothing(b, "Sohbet pantolon " + suffix, 2, "Dört Mevsim", "Klasik", "Siyah");
var bShoes = await AddClothing(b, "Sohbet ayakkabi " + suffix, 3, "Kış", "Resmi", "Siyah");
using (var json = await ChatAnswer(b, new { message = "Soğuk havada toplantı için kombin öner." }))
{
    var ids = Ids(json);
    Check(ids.Contains(bFormal) && ids.Contains(bPants) && ids.Contains(bShoes) && !ids.Contains(formal), "Mesajdan stil/hava ve kişisel gardırop");
    using var follow = await ChatAnswer(b, new { message = "Daha spor olsun", history = new[] {
        new { role = "user", text = "Soğuk havada toplantı için kombin öner.", itemIds = Array.Empty<int>() },
        new { role = "assistant", text = json.RootElement.GetProperty("message").GetString(), itemIds = ids } }});
    Check(Ids(follow).Contains(bSport) && !Ids(follow).Contains(bFormal), "Takip mesajı yeni stil tercihini uygular");
}
using (var json = await ChatAnswer(b, new { message = "Hava durumuna göre ne giyeyim?" }))
    Check(Ids(json).Length == 0 && json.RootElement.GetProperty("message").GetString()!.Contains("şehir"), "Şehir gerektiren mesajda soru sorar");
using (var json = await ChatAnswer(b, new { message = "Günlük kombin öner", allowExternalAi = true }))
    Check(json.RootElement.GetProperty("source").GetString() == "local" &&
        json.RootElement.GetProperty("warnings").GetArrayLength() > 0, "AI yapılandırılmadığında açık fallback");
Check(StyleChatService.FindCity("Ankara'da hava nasıl?") == "Ankara" &&
    StyleChatService.FindCity("şehir: Paris") == "Paris", "Şehir yazılı mesajdan çıkarılıyor");
Check(StyleChatService.ValidateAdviceIds([10000], new[] { new StylePiece(1,"A","Üst Giyim","Siyah","Kış","Günlük",null) }) is null,
    "Sohbet cevabında yabancı veya uydurma ID engelleniyor");

// Yeni sorunlara karşı regresyon: beşten fazla kişisel ayakkabı, canlı DB kayıtları, güvenli kombin kaydı.
using var c = Client();
await Register(c, $"hafta7c{suffix}@example.com");
var cTop = await AddClothing(c, "Yeni resmi gömlek " + suffix, 1, "Kış", "Resmi", "Beyaz");
var cPants = await AddClothing(c, "Yeni resmi pantolon " + suffix, 2, "Kış", "Resmi", "Siyah");
var cCoat = await AddClothing(c, "Yeni kaban " + suffix, 4, "Kış", "Resmi", "Siyah");
var cSport = await AddClothing(c, "Yeni spor üst " + suffix, 1, "Yaz", "Spor", "Mavi");
var cShorts = await AddClothing(c, "Yeni spor alt " + suffix, 2, "Yaz", "Spor", "Mavi");
var cShoes = new List<int>();
for (int i = 0; i < 7; i++)
    cShoes.Add(await AddClothing(c, $"Yeni ayakkabı {i} {suffix}", 3, i == 0 ? "Kış" : "Yaz", i == 0 ? "Resmi" : "Spor"));
using (var json = await ChatAnswer(c, new { message = "Bana ayakkabılarımı göster", allowExternalAi = true }))
    Check(json.RootElement.GetProperty("intent").GetString() == "catalog" &&
        Ids(json).ToHashSet().SetEquals(cShoes) && !Ids(json).Contains(shoes), "Tüm 7 ayakkabı, son eklenen dahil; yabancı kayıt yok");
var lastShoe = await AddClothing(c, "Kendim ekledim bot " + suffix, 3);
using (var json = await ChatAnswer(c, new { message = "Ayakkabılarımı listele" }))
    Check(Ids(json).ToHashSet().SetEquals(cShoes.Append(lastShoe)), "Yeni kayıt, sohbet sayfası yeniden açılmadan listelenir");

async Task<HttpResponseMessage> Save(HttpClient client, string name, int[] ids, bool includeToken = true)
{
    using var request = new HttpRequestMessage(HttpMethod.Post, "/api/styleassistant/save-outfit");
    if (includeToken) request.Headers.Add("RequestVerificationToken", await ApiToken(client));
    request.Content = JsonContent.Create(new { name, itemIds = ids });
    return await client.SendAsync(request);
}
using (var r = await Save(visitor, "Oturumsuz", [cTop, cPants], false)) Expect(r, HttpStatusCode.Unauthorized, "Oturumsuz kombin kaydı engeli");
using (var r = await Save(c, "CSRF", [cTop, cPants], false)) Expect(r, HttpStatusCode.BadRequest, "Kombin kayıt CSRF engeli");
using (var r = await Save(c, "Yabancı", [cTop, pants])) Expect(r, HttpStatusCode.BadRequest, "Başkasının kıyafetiyle kombin kaydı engeli");
using (var r = await Save(c, "Tekrar", [cTop, cTop])) Expect(r, HttpStatusCode.BadRequest, "Tekrarlı kıyafetle kombin kaydı engeli");
int formalSaved, sportSaved;
using (var r = await Save(c, "Kış toplantısı", [cTop, cPants, cCoat, cShoes[0]]))
{
    Expect(r, HttpStatusCode.Created, "Asistandan doğrudan kombin kaydı");
    using var doc = JsonDocument.Parse(await r.Content.ReadAsStringAsync());
    formalSaved = doc.RootElement.GetProperty("id").GetInt32();
}
using (var r = await Save(c, "Yaz sporu", [cSport, cShorts, cShoes[1]]))
{
    Expect(r, HttpStatusCode.Created, "İkinci kayıtlı kombin");
    using var doc = JsonDocument.Parse(await r.Content.ReadAsStringAsync());
    sportSaved = doc.RootElement.GetProperty("id").GetInt32();
}
using (var r = await c.GetAsync($"/Outfits/Details/{formalSaved}")) Expect(r, HttpStatusCode.OK, "Kaydedilen kombin Kombinlerim ekranında mevcut");
using (var r = await b.GetAsync($"/Outfits/Details/{formalSaved}")) Expect(r, HttpStatusCode.NotFound, "Başka kullanıcı yeni kombini göremez");
using (var json = await ChatAnswer(c, new { message = "Kombinlerimi göster" }))
    Check(json.RootElement.GetProperty("savedOutfits").EnumerateArray().Select(o => o.GetProperty("id").GetInt32()).ToHashSet().SetEquals([formalSaved, sportSaved]), "Kayıtlı kombinlerin tamamı");
using (var json = await ChatAnswer(c, new { message = "Soğuk havada toplantıya uygun kombinlerimden seç" }))
    Check(json.RootElement.GetProperty("savedOutfits")[0].GetProperty("id").GetInt32() == formalSaved, "Kayıtlı kombinlerden hava ve stile göre seçim");
using (var json = await ChatAnswer(c, new { message = "İnternette güncel trendleri araştır" }))
    Check(json.RootElement.GetProperty("message").GetString()!.Contains("AI'yi aç"), "Web aramasında AI izni gerekiyor");
Check(StyleChatService.ForecastDay("Yarın Ankara'da hava nasıl?") == 1, "Yarın için gerçek tahmin günü");
Check(StyleChatService.CatalogCategory("Ayakkabılarımı gösterir misin?") == "ayakkabi", "Kategori isteği tanıma");
Check(StyleChatService.CatalogCategory("Üst giyimimi göster") == "ust giyim", "Üst giyim listeleme");

// Canlı harici API çağrısı yok; sahte HttpMessageHandler ile yanıt/hata ve veri minimizasyonu testi.
var candidates = new List<StylePiece>
{
    new(10, "Gizli Kıyafet İsmi", "Üst Giyim", "Beyaz", "Kış", "Resmi", "/uploads/clothing/9/a.jpg"),
    new(11, "Pantolon", "Alt Giyim", "Siyah", "Kış", "Resmi", null)
};
Check(StyleRecommendationRules.ValidateAiIds([10, 999], candidates, "cold") is null, "Uydurma AI ID reddedildi");
Check(StyleRecommendationRules.ValidateAiIds([10, 10], candidates, "cold") is null, "AI tekrar ID reddedildi");
Check(StyleRecommendationRules.ValidateAiIds([10], candidates, "cold") is null, "AI mevcut zorunlu kategoriyi atlayamaz");
Check(StyleRecommendationRules.ValidateAiIds([10, 11], candidates, "cold")?.Count == 2, "AI geçerli ID listesi kabul edildi");

var config = new ConfigurationBuilder().AddInMemoryCollection(new Dictionary<string, string?>
    { ["StyleAi:ApiKey"] = "mock-not-a-real-key", ["StyleAi:Model"] = "mock-model" }).Build();
var fake = new QueueHandler();
using var fakeClient = new HttpClient(fake);
var external = new StyleExternalServices(new FakeFactory(fakeClient), config, NullLogger<StyleExternalServices>.Instance);
fake.Enqueue(HttpStatusCode.OK, JsonSerializer.Serialize(new { choices = new[] { new { message = new { content = "{\"itemIds\":[10,11]}" } } } }));
var aiOk = await external.SelectAsync(candidates, "Resmi bir kombin", "formal", "cold", CancellationToken.None);
Check(aiOk.Ids?.SequenceEqual(new[] { 10, 11 }) == true, "AI JSON yanıt ayrıştırma");
Check(fake.LastBody!.Contains("wardrobe") && !fake.LastBody.Contains("Gizli") && !fake.LastBody.Contains("uploads") &&
    !fake.LastBody.Contains("userId", StringComparison.OrdinalIgnoreCase), "AI sadece ID/etiket/talep alır");
fake.Enqueue(HttpStatusCode.TooManyRequests, "{}");
Check((await external.SelectAsync(candidates, "Günlük", "casual", "cold", CancellationToken.None)).Warning?.Contains("kota") == true,
    "AI kota hatası yakalandı");
fake.Enqueue(HttpStatusCode.OK, "{}");
Check((await external.SelectAsync(candidates, "Günlük", "casual", "cold", CancellationToken.None)).Ids is null, "Bozuk AI cevabı kontrollü");
fake.EnqueueTimeout();
Check((await external.SelectAsync(candidates, "Günlük", "casual", "cold", CancellationToken.None)).Warning?.Contains("gecikti") == true, "AI zaman aşımı");
fake.Enqueue(HttpStatusCode.OK, "{\"results\":[{\"name\":\"Ankara\",\"country\":\"Türkiye\",\"latitude\":39.93,\"longitude\":32.85}]}");
fake.Enqueue(HttpStatusCode.OK, "{\"current\":{\"temperature_2m\":6.5}}");
var weather = await external.GetWeatherAsync("Ankara", CancellationToken.None);
Check(weather.Weather?.TemperatureC == 6.5 && StyleRecommendationRules.Climate(new(), weather.Weather) == "cold", "Hava API yanıtı ve soğuk bağlam");
fake.Enqueue(HttpStatusCode.OK, "{}");
Check((await external.GetWeatherAsync("Yok", CancellationToken.None)).Weather is null, "Bilinmeyen şehir fallback");
fake.Enqueue(HttpStatusCode.ServiceUnavailable, "{}");
Check((await external.GetWeatherAsync("Ankara", CancellationToken.None)).Warning is not null, "Hava servisi kesintisi");
var chatHistory = new List<StyleChatTurn>
{
    new() { Role = "user", Text = "Resmi bir toplantıya gideceğim." },
    new() { Role = "assistant", Text = "Gömlek ve pantolon seçtim.", ItemIds = [10, 11, 999] }
};
fake.Enqueue(HttpStatusCode.OK, JsonSerializer.Serialize(new { choices = new[] { new { message = new {
    content = "{\"reply\":\"Bu kez beyaz üstle siyah pantolonu deneyelim.\",\"intent\":\"outfit\",\"itemIds\":[10,11]}" } } } }));
var actualChat = await external.ChatAsync(candidates, "Başka öner", chatHistory, "formal", "cold", 6, CancellationToken.None);
Check(actualChat.Reply!.Contains("beyaz") && actualChat.Ids!.SequenceEqual(new[] { 10, 11 }), "Model metni ve yapılandırılmış ID yanıtı");
Check(fake.LastBody!.Contains("wardrobe_chat") && fake.LastBody.Contains("history") &&
    !fake.LastBody.Contains("Gizli") && !fake.LastBody.Contains("uploads") && !fake.LastBody.Contains("999"), "AI sohbet bağlamı ve veri minimizasyonu");
fake.Enqueue(HttpStatusCode.OK, JsonSerializer.Serialize(new { choices = new[] { new { message = new {
    content = "{\"reply\":\"Geçersiz\",\"intent\":\"advice\",\"itemIds\":[999]}" } } } }));
Check((await external.ChatAsync(candidates, "Öner", [], "formal", "cold", null, CancellationToken.None)).Reply is null,
    "Model uydurma ID ile birlikte metni de reddediyor");
fake.Enqueue(HttpStatusCode.Unauthorized, "{}");
Check((await external.ChatAsync(candidates, "Öner", [], "formal", "cold", null, CancellationToken.None)).Warning!.Contains("anahtarı"),
    "Gerçek API yetki hatası kontrollü");
fake.Enqueue(HttpStatusCode.OK, JsonSerializer.Serialize(new { choices = new[] { new { message = new {
    content = "{\"reply\":\"Merhaba, nasıl yardımcı olabilirim?\",\"intent\":\"advice\",\"itemIds\":[]}" } } } }));
Check((await external.ChatAsync(candidates,"Merhaba",[],"casual","mild",null,CancellationToken.None)).Reply!.StartsWith("Merhaba"),
    "AI selam mesajına kombin oluşturmadan yanıt verebilir");
fake.Enqueue(HttpStatusCode.OK, """{"results":[{"name":"Ankara","country":"Türkiye","latitude":39.93,"longitude":32.85}]}""");
fake.Enqueue(HttpStatusCode.OK, """{"daily":{"time":["2026-12-18","2026-12-19"],"temperature_2m_min":[1,3],"temperature_2m_max":[8,11],"precipitation_probability_max":[20,80],"weather_code":[2,61]}}""");
var forecast = await external.GetWeatherAsync("Ankara", CancellationToken.None, 1);
Check(forecast.Weather?.Date == "2026-12-19" && forecast.Weather.MinC == 3 && forecast.Weather.MaxC == 11 &&
    forecast.Weather.RainProbability == 80 && forecast.Weather.Condition == "Yağmurlu", "Yarın gerçek günlük tahmin ayrıştırması");
fake.Enqueue(HttpStatusCode.OK, """{"output":[{"type":"web_search_call","status":"completed"},{"type":"message","content":[{"type":"output_text","text":"Moda kaynağı.","annotations":[{"type":"url_citation","start_index":0,"end_index":12,"url":"https://example.org/style","title":"Moda"}]}]}]}""");
var research = await external.SearchWebAsync("Moda trendlerini araştır", CancellationToken.None);
Check(research.Reply == "Moda kaynağı." && research.Citations.Count == 1 && research.Citations[0].Url == "https://example.org/style" &&
    fake.LastBody!.Contains("web_search") && !fake.LastBody.Contains("\"wardrobe\":"), "Web araması gerçek araç isteği ve kaynak ayrıştırma");
fake.Enqueue(HttpStatusCode.OK, """{"output":[{"type":"message","content":[{"type":"output_text","text":"Uydurma sonuç","annotations":[]}]}]}""");
Check((await external.SearchWebAsync("Moda", CancellationToken.None)).Reply is null, "Web araması doğrulanmamış yanıta güvenmez");
Console.WriteLine("HAFTA 7 HTTP VE SERVIS TESTLERI BASARILI");

sealed class FakeFactory(HttpClient client) : IHttpClientFactory
{
    public HttpClient CreateClient(string name) => client;
}
sealed class QueueHandler : HttpMessageHandler
{
    private readonly Queue<Func<HttpResponseMessage>> responses = new();
    public string? LastBody { get; private set; }
    public void Enqueue(HttpStatusCode status, string body) =>
        responses.Enqueue(() => new HttpResponseMessage(status) { Content = new StringContent(body) });
    public void EnqueueTimeout() => responses.Enqueue(() => throw new TaskCanceledException("mock timeout"));
    protected override async Task<HttpResponseMessage> SendAsync(HttpRequestMessage request, CancellationToken ct)
    {
        LastBody = request.Content is null ? null : await request.Content.ReadAsStringAsync(ct);
        return responses.Dequeue()();
    }
}
