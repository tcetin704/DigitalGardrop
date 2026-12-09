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
