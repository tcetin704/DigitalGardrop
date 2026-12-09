using System.Net;
using System.Net.Http.Json;
using System.Text.Json;
using System.Text.RegularExpressions;

var baseUri = new Uri(args[0]);
var suffix = Guid.NewGuid().ToString("N")[..10];
using var a = Client();
using var b = Client();
using var admin = Client();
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
    using var registered = await PostForm(c, "/Account/Register", token, ("DisplayName", "Hafta6 Test"), ("Email", email), ("Password", password), ("ConfirmPassword", password));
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


async Task<JsonElement> Json(HttpClient c,string url) { using var r=await c.GetAsync(url); Expect(r,HttpStatusCode.OK,url); using var doc=JsonDocument.Parse(await r.Content.ReadAsStringAsync()); return doc.RootElement.Clone(); }
async Task<JsonElement?> Api(HttpClient c,HttpMethod method,string path,HttpStatusCode expected,object? body=null,bool token=true)
{
    using var req=new HttpRequestMessage(method,path);
    if(token) req.Headers.Add("RequestVerificationToken",(await Json(c,"/api/posts/antiforgery-token")).GetProperty("requestToken").GetString());
    if(body!=null) req.Content=JsonContent.Create(body);
    using var r=await c.SendAsync(req); Expect(r,expected,$"{method} {path}");
    var raw=await r.Content.ReadAsStringAsync(); if(string.IsNullOrWhiteSpace(raw)||r.Content.Headers.ContentType?.MediaType?.Contains("json")!=true) return null; using var doc=JsonDocument.Parse(raw); return doc.RootElement.Clone();
}
void Check(bool condition,string name) { if(!condition) throw new Exception(name); Console.WriteLine("OK: "+name); }
var emailAdmin=$"hafta6admin{suffix}@example.com";
await CheckStatus(a,"/Social",HttpStatusCode.Redirect,"Oturumsuz sosyal akış engeli");
await Register(a,$"hafta6a{suffix}@example.com"); await Register(b,$"hafta6b{suffix}@example.com");
await Register(admin,emailAdmin);
using(var r=await b.GetAsync("/SocialModeration")){Check(r.StatusCode==HttpStatusCode.Forbidden||r.StatusCode==HttpStatusCode.Redirect,"Normal kullanıcı moderasyona erişemez");}
using(var r=await b.GetAsync("/Social")){Expect(r,HttpStatusCode.OK,"Boş akış"); await CheckText(r,"henüz gönderi yok","Boş akış mesajı");}
var c1=await AddClothing(a,"Sosyal Ceket "+suffix,1); var c2=await AddClothing(a,"Sosyal Pantolon "+suffix,2);
int outfit;
using(var r=await SaveOutfit(a,"/Outfits/Create",await FormToken(a,"/Outfits/Create"),"Sosyal kombin "+suffix,c1,c2)){Expect(r,HttpStatusCode.Redirect,"Kombin oluştur");outfit=int.Parse(r.Headers.Location!.OriginalString.TrimEnd('/').Split('/').Last());}
await Api(b,HttpMethod.Post,"/api/posts",HttpStatusCode.NotFound,new{outfitId=outfit,text="Yabancı kombin"});
await Api(a,HttpMethod.Post,"/api/posts",HttpStatusCode.BadRequest,new{outfitId=outfit,text=""});
await Api(a,HttpMethod.Post,"/api/posts",HttpStatusCode.BadRequest,new{outfitId=outfit,text="CSRF"},false);
int post;
using(var r=await PostForm(a,"/Social/Create",await FormToken(a,"/Social/Create"),("outfitId",outfit.ToString()),("text","<script>alert(1)</script> Sosyal test"))){Expect(r,HttpStatusCode.Redirect,"MVC paylaşım");post=int.Parse(r.Headers.Location!.OriginalString.TrimEnd('/').Split('/').Last());}
using(var r=await b.GetAsync($"/Social/Details/{post}")){Expect(r,HttpStatusCode.OK,"Diğer kullanıcı gönderiyi görür");var html=await r.Content.ReadAsStringAsync();Check(!html.Contains("<script>alert(1)</script>")&&html.Contains("&lt;script&gt;"),"Razor HTML encoding");}
await Api(b,HttpMethod.Put,$"/api/posts/{post}/like",HttpStatusCode.NoContent);
await Api(b,HttpMethod.Put,$"/api/posts/{post}/like",HttpStatusCode.NoContent);
Check((await Json(a,$"/api/posts/{post}")).GetProperty("post").GetProperty("likeCount").GetInt32()==1,"Tekil beğeni");
await Api(b,HttpMethod.Delete,$"/api/posts/{post}/like",HttpStatusCode.NoContent);
Check((await Json(a,$"/api/posts/{post}")).GetProperty("post").GetProperty("likeCount").GetInt32()==0,"Beğeni kaldırıldı");
await Api(b,HttpMethod.Post,$"/api/posts/{post}/comments",HttpStatusCode.BadRequest,new{text="   "});
var comment=(await Api(b,HttpMethod.Post,$"/api/posts/{post}/comments",HttpStatusCode.Created,new{text="Deneme yorum"}))!.Value.GetProperty("id").GetInt32();
await Api(a,HttpMethod.Delete,$"/api/posts/{post}/comments/{comment}",HttpStatusCode.NotFound);
await Api(b,HttpMethod.Delete,$"/api/posts/{post}/comments/{comment}",HttpStatusCode.NoContent);
var modComment=(await Api(b,HttpMethod.Post,$"/api/posts/{post}/comments",HttpStatusCode.Created,new{text="Moderasyon yorumu"}))!.Value.GetProperty("id").GetInt32();
await Api(b,HttpMethod.Delete,$"/api/posts/{post}",HttpStatusCode.NotFound);
using(var r=await PostForm(b,$"/SocialModeration/Delete/{post}",await FormToken(b,$"/Social/Details/{post}"))){Check(r.StatusCode==HttpStatusCode.Forbidden||r.StatusCode==HttpStatusCode.Redirect,"Normal kullanıcı moderasyon POST engeli");}
Check((await Json(a,$"/api/posts/{post}")).GetProperty("post").GetProperty("commentCount").GetInt32()==1,"Yetkisiz silme gerçekleşmedi");
// Promote only the throwaway test account in the isolated database, never a real user.
var tmp=Path.GetFullPath(args[1]); var dbFile=Path.Combine(tmp,"test.db");
if(!File.Exists(dbFile)) dbFile=Path.Combine(tmp,"web","digitalgardrop_mac.db");
Check(File.Exists(dbFile)&&Path.GetFullPath(dbFile).StartsWith(tmp+Path.DirectorySeparatorChar),"İzole test veritabanı");
var sql=$"INSERT OR IGNORE INTO AspNetUserRoles(UserId,RoleId) SELECT u.Id,r.Id FROM Users u,AspNetRoles r WHERE u.Email='{emailAdmin}' AND r.NormalizedName='ADMIN'; UPDATE Users SET Role='Admin' WHERE Email='{emailAdmin}'; SELECT COUNT(*) FROM AspNetUserRoles ur JOIN Users u ON u.Id=ur.UserId JOIN AspNetRoles r ON r.Id=ur.RoleId WHERE u.Email='{emailAdmin}' AND r.NormalizedName='ADMIN';";
var psi=new System.Diagnostics.ProcessStartInfo("sqlite3"){RedirectStandardOutput=true,RedirectStandardError=true};psi.ArgumentList.Add(dbFile);psi.ArgumentList.Add(sql);using(var proc=System.Diagnostics.Process.Start(psi)!){var result=await proc.StandardOutput.ReadToEndAsync();var error=await proc.StandardError.ReadToEndAsync();await proc.WaitForExitAsync();Check(proc.ExitCode==0&&result.Trim()=="1","Test Admin rolü: "+error);}
using var moderator=Client();
using(var r=await PostForm(moderator,"/Account/Login",await FormToken(moderator,"/Account/Login"),("Email",emailAdmin),("Password",password))){Expect(r,HttpStatusCode.Redirect,"Admin giriş");}
await CheckStatus(moderator,"/SocialModeration",HttpStatusCode.OK,"Admin moderasyon erişimi");
using(var r=await PostForm(moderator,$"/SocialModeration/DeleteComment/{post}",await FormToken(moderator,$"/SocialModeration/Details/{post}"),("commentId",modComment.ToString()))){Expect(r,HttpStatusCode.Redirect,"Admin yorum silme");}
Check((await Json(a,$"/api/posts/{post}")).GetProperty("post").GetProperty("commentCount").GetInt32()==0,"Yorum moderasyonu doğrulandı");
for(int n=0;n<10;n++) await Api(a,HttpMethod.Post,"/api/posts",HttpStatusCode.Created,new{outfitId=outfit,text="Sayfalama "+n});
var page1=await Json(b,"/api/posts?page=1");var page2=await Json(b,"/api/posts?page=2");
Check(page1.GetProperty("posts").GetArrayLength()==10&&page1.GetProperty("more").GetBoolean()&&page2.GetProperty("posts").GetArrayLength()==1,"Sayfalama");
using(var r=await PostForm(moderator,$"/SocialModeration/Hide/{post}",await FormToken(moderator,"/SocialModeration"))){Expect(r,HttpStatusCode.Redirect,"Admin gönderi gizleme");}
await CheckStatus(b,$"/api/posts/{post}",HttpStatusCode.NotFound,"Gizli gönderi görünmez");
using(var r=await PostForm(moderator,$"/SocialModeration/Delete/{post}",await FormToken(moderator,"/SocialModeration"))){Expect(r,HttpStatusCode.Redirect,"Admin gönderi silme");}
await CheckStatus(a,$"/api/posts/{post}",HttpStatusCode.NotFound,"Silinen gönderi bulunamaz");
using(var r=await PostForm(a,$"/Outfits/Delete/{outfit}",await FormToken(a,$"/Outfits/Delete/{outfit}"))){Expect(r,HttpStatusCode.Redirect,"Kombin silme");}
Check((await Json(b,"/api/posts")).GetProperty("posts").GetArrayLength()==0,"Kombin silindiğinde gönderiler kaldırılır");
Console.WriteLine("HAFTA 6 HTTP TESTLERI BASARILI");
