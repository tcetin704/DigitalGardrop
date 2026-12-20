# Dijital Gardırop

ASP.NET Core MVC ve Flutter teknolojileriyle geliştirilen web ve mobil tabanlı dijital gardırop platformu.

## Projenin Amacı

Kullanıcıların kıyafetlerini dijital ortamda yönetmesini, kombin oluşturmasını ve ilerleyen aşamalarda kombinlerini diğer kullanıcılarla paylaşmasını sağlamak.

## Kullanılan Teknolojiler

- ASP.NET Core MVC (.NET 10)
- ASP.NET Core Web API
- ASP.NET Core Identity
- Entity Framework Core
- Microsoft SQL Server
- SQLite
- C#
- Flutter / Dart
- Razor Views
- HTML, CSS, Bootstrap
- Swagger / OpenAPI
- Git ve GitHub

## Proje Yapısı

- `DigitalGardrop_web/`: Web uygulaması ve REST API
- `mobile/`: Flutter mobil uygulaması
- `mobile/docs/`: API sözleşmeleri ve teknik dokümantasyon

## 1. Hafta: MVC Altyapısı

- MVC proje yapısı
- Ana sayfa ve navigasyon
- Kıyafet veri modeli
- Kıyafet listeleme ve ekleme
- Model Binding

## 2. Hafta: Veritabanı Entegrasyonu

- Entity Framework Core
- SQL Server bağlantısı
- Form doğrulama
- Kıyafet detay, düzenleme ve silme işlemleri
- Kullanıcı, kategori ve kıyafet ilişkileri
- Migration yönetimi
- Kalıcı veri saklama

## 3. Hafta: Kimlik Doğrulama ve Web API

- ASP.NET Core Identity entegrasyonu
- Kullanıcı kaydı, giriş ve çıkış
- UserManager, SignInManager ve RoleManager
- Admin ve User rolleri
- Rol tabanlı yetkilendirme
- Yönetici paneli
- Parola güvenlik politikası
- Başarısız girişlerde hesap kilitleme
- REST API CRUD işlemleri
- Swagger/OpenAPI
- Anti-forgery koruması
- SQL Server ve SQLite desteği
- Mevcut kullanıcı kayıtlarını koruyan veritabanı geçişi

## REST API

| Metot | Endpoint | Başarılı yanıt |
|---|---|---|
| GET | /api/clothingitems | 200 |
| GET | /api/clothingitems/{id} | 200 |
| POST | /api/clothingitems | 201 |
| PUT | /api/clothingitems/{id} | 204 |
| DELETE | /api/clothingitems/{id} | 204 |
| GET | /api/clothingitems/antiforgery-token | 200 |

Ayrıntılı istek ve yanıt JSON örnekleri:

[API Sözleşmesi](mobile/docs/api_sozlesmesi.md)

[Mobil Uygulama Dokümantasyonu](mobile/README.md)

## Veritabanı

Temel tablolar:

- Users
- Categories
- ClothingItems

Identity tabloları:

- AspNetRoles
- AspNetUserRoles
- AspNetUserClaims
- AspNetRoleClaims
- AspNetUserLogins
- AspNetUserTokens

Windows geliştirme ortamında SQL Server, Mac geliştirme ortamında SQLite kullanılabilir.

## Projeyi Çalıştırma

Gereksinimler: .NET 10 SDK, Flutter SDK ve kullanılacak veritabanı altyapısı.

Web projesi klasörü:

`DigitalGardrop_web/DigitalGardrop.Web`

SQL Server bağlantı ayarları yapılandırıldıktan sonra `dotnet ef database update` ve `dotnet run` komutları çalıştırılır.

SQLite geliştirme ortamı için:

`dotnet run -- --Database:Provider Sqlite`

Mobil uygulama `mobile/` klasöründe `flutter pub get` ve `flutter run` komutlarıyla başlatılır.

## Web Sayfaları

- `/` Ana sayfa
- `/Account/Login` Giriş
- `/Account/Register` Kayıt
- `/ClothingItems` Gardırobum
- `/Profile` Kullanıcı profili
- `/Admin` Yönetici paneli
- `/swagger` API dokümantasyonu

## Dersler

- BLM4581 Ağ Tabanlı Teknolojiler ve Uygulamaları
- iOS / Mobil Uygulama Geliştirme

Her iki ders kapsamında ortak backend ve veritabanı altyapısı kullanılmaktadır.

## 5. Hafta: Kombin yönetimi

- `/Outfits`: kişisel kombin listesi, oluşturma, detay, düzenleme ve silme.
- Kombin adı 3–80, isteğe bağlı açıklama en fazla 500 karakter; 2–30 farklı kıyafet seçilir.
- Kategori filtreli fotoğraflı katalog ve basit canlı önizleme; görseller mevcut gardırop kayıtlarından alınır.
- Outfits (UserId) ve OutfitItems (OutfitId, ClothingItemId, Position) ilişkileri; birleşik anahtar tekrarı engeller.
- Bir kıyafet silinirse bağlantısı kaldırılır; kombin korunur ve eksik parçalar uyarısı gösterilir. Kombin silinirse kıyafetler korunur.
- Kullanıcı yalnızca kendi kombinlerini ve kıyafetlerini seçebilir; bu kişisel ekranda Admin için de aynı sahiplik kuralı geçerlidir.
- Mac SQLite: uygulama başlangıcında mevcut dosya yedeklenip kombin tabloları eklenir. SQL Server: EF Core `AddOutfitsAndOutfitItems` migration'ı uygulanır.
- İzole HTTP kabul testi: `bash tools/hafta5-test/run.sh` (geçici SQLite veritabanı; gerçek kayıtlar kullanılmaz).

## 6. Hafta – Sosyal paylaşım ve moderasyon

- `/Social`: oturum açmış kullanıcılar için 10 gönderilik sayfalı akış; `/Social/Mine`: kendi gönderileri.
- `/Social/Create`: yalnızca kendi, en az iki parçalı kombinini 1–1000 karakter açıklamayla paylaşma; paylaşım canlı kombin verisini kullanır. Kombin silinirse gönderi, yorumlar ve beğeniler silinir.
- Gönderi detayı: beğeni ekle/kaldır, 1–500 karakter yorum, kendi yorumunu veya gönderisini silme. Yerel yüklemeler yalnız paylaşılmış kombin üzerinden sunulur; harici görseller çekilmez.
- `/SocialModeration`: Admin rolü ile gönderi listele, gizle, sil, yorum kaldır; mevcut `/Admin` kullanıcı paneli bağlantısı. Gizlenen gönderi diğer kullanıcılara gösterilmez.
- `/api/posts` GET/POST; `/api/posts/{id}` GET/DELETE; `/api/posts/{id}/like` PUT/DELETE; `/api/posts/{id}/comments` POST; `/api/posts/{id}/comments/{commentId}` DELETE. Cookie oturumu ve değişikliklerde `RequestVerificationToken` başlığı gerekir; token GET `/api/posts/antiforgery-token`.
- Posts, Likes ve Comments EF Core ilişkileri. Likes birleşik PK; Users silme kısıtlı, Outfits/Posts silme zinciri yalnız sosyal bağımlıları kaldırır. Razor varsayılan HTML encoding korunur.
- Mac SQLite: otomatik yedekli ek şema güncellemesi. SQL Server: `AddSocialPostsLikesComments` migration oluşturulur; Windows'ta gerçek SQL Server üzerinde uygulanmalıdır.
- İzole HTTP kabul testi: `bash tools/hafta6-test/run.sh`. Gerçek veritabanı kullanılmaz; geçici test hesabına yalnız test DB'sinde Admin rolü verilir.

## 7. Hafta – Stil asistanı ve bağlamsal öneri

- `/StyleAssistant`: oturum gerektiren, talep/yanıt arayüzü, isteğe bağlı stil/hava seçimi ve gardırop kataloğu. Öneri gerçek kıyafet ID'lerini gösterir; kullanıcı seçerse yalnız o alt küme değerlendirilir (en çok 30 seçim, otomatik katalog sınırı 120). Sohbet arayüzü son dört tamamlanmış turu tarayıcı belleğinde tutar; kalıcı sohbet geçmişi tutulmaz.
- Yerel C# kural motoru: renk, stil, mevsim ve kategori bazında öneri; eksik temel parçaları belirtir. Anahtar olmasa da çalışır. Bu yol harici yapay zekâ değildir.
- İsteğe bağlı OpenAI metin modeli: kullanıcı açık onay verirse yalnız talep ve kıyafet ID/etiketleri gönderilir; görseller, hesap bilgileri, kıyafet adları ve şehir alanı gönderilmez. Kişisel bilgi talebe yazılmamalıdır. Harici yanıttaki ID'ler ve mevcut temel kategoriler sunucuda denetlenir.
- Şehir alanı doldurulursa Open-Meteo geocoding ve güncel sıcaklık servisi çağrılır; konum izni istenmez. Şehir seçimi, yazılan ad için ilk eşleşmedir. Hava seçimi açıkça yapılmışsa bu tercih gerçek hava bağlamına üstün gelir. Kaynak: https://open-meteo.com/
- Harici servis kota, ağ, geçersiz yanıt ve zaman aşımı hataları yerel öneriye/fallback bağlama döner. HTTP istekleri kullanıcı başına dakikada 12 ile sınırlandırılır.
- Yeni veritabanı tablosu veya migration gerekmiyor. Öneriler mevcut ClothingItems tablosundan yalnız giriş yapan kullanıcının kayıtlarıyla hesaplanır (Admin de buna dahil).

### İsteğe bağlı AI anahtarının kurulması

OpenAI API erişimi ayrı bir API hesabı/harcama kotası gerektirir; ChatGPT aboneliği API kotası sağlamaz. Anahtarı Git'e ekleme.

```bash
cd DigitalGardrop_web/DigitalGardrop.Web
dotnet user-secrets set "StyleAi:ApiKey" "KENDI_API_ANAHTARIN"
dotnet user-secrets set "StyleAi:Model" "gpt-6.1-terra"
# Mac:
dotnet run -- --Database:Provider Sqlite
```

`StyleAi__ApiKey`, `StyleAi__Model` ortam değişkenleri de kullanılabilir. AI bağlantısı anahtar/model erişimine bağlıdır; uygulamanın yerel modu için anahtar gerekli değildir.

### Stil önerisi REST sözleşmesi

- GET `/api/styleassistant/antiforgery-token`: `{ "requestToken": "..." }`
- POST `/api/styleassistant/recommend`: Identity oturum çerezi ve `RequestVerificationToken` başlığı zorunludur.
- İstek örneği: `{"prompt":"Soğuk havada toplantı için kombin","occasion":"auto","climate":"auto","city":null,"selectedIds":[],"allowExternalAi":false}`.
- occasion: auto/casual/formal/sport; climate: auto/warm/mild/cold. Şehir, seçilen ID'ler ve AI onayı isteğe bağlıdır.
- 200 JSON: source (ai/local), message, occasion, climate, weather (location, temperatureC veya null), items (id, name, category, color, season, style, imageUrl), missingCategories, warnings.
- 400 geçersiz talep/seçim/CSRF; 401 oturum yok; 429 istek sınırı. Başka kullanıcıya veya silinmiş kayda ait ID kabul edilmez.
- `bash tools/hafta7-test/run.sh`: geçici SQLite ile HTTP, sahte HttpMessageHandler ile gerçek anahtar olmadan AI/hava hata ve başarı sözleşmesi testleri. Gerçek sağlayıcı doğrulaması için yetkili API anahtarı ve ağ erişimi gerekir.


### 7. hafta ek geliştirme: Mesaj tabanlı AI sohbeti

- `/StyleAssistant` yalnızca sohbet mesajı alır; kategori, stil ve mevsim açılır listeleri kaldırılmıştır.
- `POST /api/styleassistant/chat`: Identity oturumu ve RequestVerificationToken zorunlu. Örnek: `{"message":"Soğuk havada toplantıya gidiyorum, kombin öner","history":[],"allowExternalAi":false}`.
- Yanıt: `source` (ai/local), `message`, `intent` (outfit/advice), `items`, `weather`, `missingCategories`, `warnings`. Geçmiş en çok sekiz mesaj (dört tamamlanmış tur), user/assistant sırayla; her tur role/text/itemIds alanlarıyla gönderilir.
- AI etkinleştirilince OpenAI Chat Completions üzerinden JSON Schema ile doğal Türkçe yanıt + gerçek kıyafet ID'leri alınır. Sunucu kimlikleri kişisel gardıropla doğrular; geçersiz yanıt yerel moda döner. Selamlaşma ve genel stil sorularında zorunlu kombin oluşturulmaz.
- Takip mesajları önceki stili/hava bağlamını ve seçilmiş parçaları kullanabilir. Yerel mod sınırlı kural/anahtar kelime davranışıdır; açık uçlu gerçek sohbet AI ile çalışır.
- Şehir hava bağlamlı mesajdan çıkarılır (Türkiye illeri ve `şehir: Paris` biçimi); mevcut sıcaklık alınır, konum tahmin edilmez.
- Git'e API anahtarı eklenmez. Kullanıcı açık onay vermeden mesaj ve geçmiş harici AI'ye gönderilmez. Mesaj ve geçmiş içinde yazılan veriler gönderilebilir, bu nedenle kişisel bilgi yazılmamalıdır. Fotoğraf, kıyafet adı ve profil alanları ayrıca gönderilmez.
- Varsayılan model `gpt-6.1-terra`. Kullanıcı hesabının model erişimi ve API harcama kotası gereklidir.
- Önceki `/recommend` endpoint'i mobil uyumluluk için korunmuştur.


### 7. hafta – Stil asistanı: kişisel katalog, canlı web ve kayıtlı kombinler

- “Ayakkabılarımı göster” / “Tüm kıyafetlerimi listele”: AI yerine her seferinde kullanıcının güncel, kendi kayıtlarını sorgular; listeleme 5/120 parça sınırına tabi değildir.
- “Yarın Ankara'da hava nasıl?”: Open-Meteo ile bugünkü/yarınki/öbür günün tarihli günlük min–maksimum sıcaklık, yağış olasılığı ve hava koşulları; anlık veriler ayrıca işaretlenir. Şehir mesajdan alınır, konum izni kullanılmaz.
- “İnternette güncel moda trendlerini araştır”: OpenAI Responses API `web_search`; kaynaklar tıklanabilir. AI onayı zorunlu; yalnız mevcut mesaj gönderilir, web araç çağrıları ek maliyet yaratabilir.
- Öneri altındaki “Kombinlerime ekle”: kıyafetler tekrar sahiplik kontrolünden geçirilir; `Outfits` / `OutfitItems` tablolarına kaydedilir. Yeni migration gerekmez.
- “Kombinlerimi göster” / “Kayıtlı kombinlerimden toplantıya uygun olanı seç”: yalnız kişisel kayıtlı kombinler; seçim mevcut etiketlere, mevsim/hava, renk, stil ve eksik kategori puanına göre yapılır.
- AI'nin kıyafet seçimi en yeni 120 kayıtla sınırlıdır; kullanıcı katalog listelemesi ve yerel seçim bu sınıra tabi değildir. Arama ve hava hizmetleri hata durumunda açık uyarı verir.
- Test: `bash tools/hafta7-test/run.sh` (izole SQLite, sahte dış servis yanıtları).

## 8. hafta – Sanal deneme ve Flutter veri senkronizasyonu

- Web'de **Sanal Deneme**, mobilde Ana Sayfa → Sanal deneme. Fotoğraflı bir kıyafet veya 2–10 parçalı bir kombin ve kullanıcının kendi giyinik fotoğrafı seçilir. Açık onay sonrası arka planda çalışır. Geçmişte bekleyen, başarılı ve başarısız denemeler görülür.
- Sanal deneme 2–10 parçalık kombinleri kabul eder (tek parça seçimi de devam eder). Seçilemeyen kartlarda gerçek parça sayısı ve fotoğrafı eksik/okunamayan parçaların isimleri gösterilir. Görsellerin sahipliği, formatı ve boyutu korunur; büyük kombinler daha fazla girdi maliyeti yaratabilir.
- `TryOnResults` tablosu kullanıcı, kıyafet/kombin, durum, zaman ve özel JPEG sonucunu saklar. Tek kullanımlık fotoğraf DB'ye yazılmaz; ayrıca kaydedilen profil fotoğrafları şifrelenmiş dosya olarak saklanır. Denemeler ve görseller yalnız sahibine açıktır. Denemeyi silmek uygulamadaki sonucu kaldırır; başlamış sağlayıcı isteğinin ücreti geri alınmaz. Yerel yedeklerde eski sonuç bulunabilir.
- Mac'te SQLite açılışta mevcut dosyayı yedekler ve yeni tabloyu ekler. Windows SQL Server'da `dotnet ef database update -- --Database:Provider SqlServer` ile sürüm geçişi yapılır.
- Yapay zekâ görüntü düzenleme için OpenAI Images API (`gpt-image-2`, düşük kalite, 1024×1536) seçildi. Halihazırda sunucudaki `StyleAi:ApiKey` kullanılabilir. Ayrı anahtar gerekirse `TryOn:ApiKey`, model değiştirmek gerekirse `TryOn:Model` user-secrets üzerinden tanımlanır. `TryOn:Enabled=false` ile dış çağrı kapatılır. Anahtar mobil istemciye veya Git'e yazılmaz. Model erişimi ve ücretli API bakiyesi gerekir. Tahmini sonuç gerçek beden, ölçü veya kumaş uygunluğu garantisi vermez. Girdi boyutu ve iş sayısı sınırlıdır. Yerel işlem kuyruğu tek sunucu içindir; yeniden başlatmada yarım kalan denemeler hata olarak işaretlenir.
- OpenAI modeli ve maliyet bilgileri: https://developers.openai.com/api/docs/models/gpt-image-2 ve https://developers.openai.com/api/docs/pricing . Görüntü düzenleme maliyeti girdi ve çıktıya bağlıdır; ayrı bir yerel sanal deneme modeli eğitilmedi.
- Mobilde giriş yapılan sunucuya ait kombinler listelenir, yeni kombin aynı veritabanına kaydedilir. Gardırop sekmesine dönüşte ve uygulama ön plana geldiğinde yenilenir. Stil asistanı sohbeti de mevcut backend üzerinden çalışır.
- Web ve iOS Simulator'da aynı sunucu ve hesap kullanılmalıdır: `http://localhost:5038`. Android emülatöründe `http://10.0.2.2:5038`. Farklı bilgisayarlardaki SQLite/SQL Server dosyaları kendiliğinden birleşmez. Gerçek cihaz veya ekipçe ortak sunucu için erişilebilir ve HTTPS ile korunan aynı API adresi gerekir.
- `bash tools/hafta8-test/run.sh` izole SQLite ile yetkilendirme, ortak kombin API'si ve sağlayıcı kapalı hata akışını kontrol eder. Gerçek ücretli model çağrısı yapılmaz. `cd mobile && flutter pub get && flutter test` mobil testleri çalıştırır.

### Arayüz yenilemesi ve kalıcı stil sohbeti arşivi (8. hafta sonrası)

- Uygulamanın kök adresi giriş yapan kullanıcıyı gardırobuna, giriş yapmayanı giriş ekranına yönlendirir. Eski boş kategori sayfası kaldırıldı.
- Tüm gelişmiş gezinme bağlantıları sağdan açılan, klavyeyle (Escape) kapatılabilir Bootstrap menüdedir. Dar ekran kart/filtre, form, sohbet ve sanal deneme görünümü düzenlendi.
- Web stil asistanı konuşmaları **StyleConversations** tablosunda, kullanıcıya özel, sunucu tarafından üretilen yapılandırılmış yanıtlarla saklar. Adı ilk mesajdan oluşturulur; arşivden açma, arama, yeniden adlandırma ve silme desteklenir. Bir konuşma 80 mesaj-yanıt çiftine (ayrıca 1,5 milyon JSON karakterine), arşiv 100 konuşmaya kadar saklanır. Önceki 4 mesaj-yanıt çifti stil asistanı bağlamında kullanılır. Bu yükseltme öncesi saklanmamış mesajlar geri getirilemez.
- Harici AI onayı yeniden açılan/yeni konuşmada varsayılan kapalıdır. Sohbetler veritabanında tutulur; farklı makinelerde ancak aynı sunucu/veritabanını kullanıyorlarsa aynı arşiv görünür. Yerel yedekler önceki kayıtları içerebilir.
- Mac SQLite: ilk çalıştırmada eksik tablo oluşturulur; mevcut veritabanı otomatik yedeklenir. Windows SQL Server: yeni migration için `dotnet ef database update -- --Database:Provider SqlServer`. Var olan veritabanı veya API anahtarları kurulum dosyasına eklenmez.
- Test: proje kökünden `bash tools/arayuz-test/run.sh` (izole geçici SQLite, gerçek OpenAI kapalı). Web arşiv API'si mevcut mobil sohbet API'sini bozmaz; Flutter arşiv arayüzü ayrı bir sonraki geliştirmedir.

### Sanal deneme profili ve podyum

- Web sanal deneme ekranı, kullanıcıya ait ön/yan/arka görünüş fotoğraflarıyla boy/göğüs/bel/kalça ölçülerini bir defa kaydetmeye izin verir. Dosya `App_Data/TryOnProfiles` altında ASP.NET Core Data Protection ile şifreli saklanır; `wwwroot` dışındadır ve başka kullanıcıya açılamaz. Profil silme API'si vardır.
- Her denemede kayıtlı profil seçilebilir; o istekte üç fotoğraf ve ölçüler görsel sağlayıcısına yeniden gönderilir. Açık deneme onayı gerekir. API anahtarı yoksa profil sağlayıcıya gönderilmez ve görsel üretilemez. Üretici stüdyo arka planı ister.
- **Sanal Podyumum**, sadece kullanıcının sahip olduğu başarılı/başarısız denemeleri ve özel sonuç görsellerini listeler; görseli silme işlemi de aynı sahiplik kontrolünü kullanır.
- Kıyafet fotoğrafları 1024×1024 nötr katalog tuvaline dönüştürülür. Yükleme formundaki isteğe bağlı AI temizliği, açık kullanıcı seçimiyle OpenAI Images API'ye gönderilebilir ve ek ücret doğurabilir.
- Sanal deneme sonucu şu an 2D görseldir. Gerçek 3D ağ/mesh gösterimi ve tek fotoğraftaki birden fazla kıyafeti otomatik ayrı kayda dönüştürme bu pakette yoktur; ayrıca 3D modelleme/segmentasyon servisi gerekir. İnternet adresinden kıyafet içe aktarma da henüz eklenmedi.
- Üretim sunucusuna geçerken `App_Data/TryOnProfiles` ve ASP.NET Core Data Protection anahtarları kalıcı ve yedekli depolanmalıdır; anahtar kaybı şifreli profilleri okunamaz hale getirir.
