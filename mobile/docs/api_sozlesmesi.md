# Mobil – Web API Sözleşmesi

> **Durum (6. hafta, güncellendi):** Mobil giriş/kayıt/çıkış JSON hesap
> API'sine taşındı; hesap, kategori ve fotoğraf yükleme uç noktaları
> eklendi; görsel adresinde sahiplik doğrulaması ve HTTPS kuralları
> getirildi.
>
> **Önceki durum (4. hafta):** Web ekibinin yazdığı
> `ClothingItemsApiController` ve `AccountController` incelenerek bu belge
> gerçek backend'e göre güncellendi. Flutter uygulaması SQL Server'a doğrudan
> bağlanmaz, yalnızca bu REST API'yi kullanır.


## Kimlik doğrulama (ASP.NET Core Identity)

Backend, ASP.NET Core Identity altyapısını kullanmaktadır. Kullanıcı yönetimi UserManager, SignInManager ve RoleManager servisleri üzerinden gerçekleştirilir.

Web sitesi giriş ve kaydı MVC formlarıyla (`/Account/Login`,
`/Account/Register`) yapar. **Mobil uygulama 6. haftadan itibaren JSON
hesap API'sini (`AccountApiController`) kullanır.** Oturum her iki yolda da
aynı Identity çerezidir (`DigitalGardrop.Identity`); kurallar (parola,
kilitleme, kayıtlı e-posta) aynıdır.

| İstek | Gövde | Yanıt |
|---|---|---|
| `POST /api/account/login` | `{ "email", "password" }` | 200 + hesap bilgisi + oturum çerezi · 400 doğrulama · 401 hatalı bilgi · 423 hesap kilitli |
| `POST /api/account/register` | `{ "displayName", "email", "password", "confirmPassword" }` | 201 + hesap bilgisi (otomatik giriş yok) · 400 alan hataları |
| `POST /api/account/logout` | — (antiforgery başlığı) | 204, sunucu oturumu kapatır ve çerezi siler · 401 oturum yok |
| `GET /api/account/me` | — | 200 hesap bilgisi · 401 |

- Giriş ve kayıt oturum öncesi olduğu için antiforgery istemez
  (`[IgnoreAntiforgeryToken]`); bunun yerine yalnızca
  `Content-Type: application/json` kabul edilir (`[Consumes]`, aksi 415).
  Başka bir sitedeki HTML formu bu içerik türünü gönderemez ve CORS açık
  olmadığı için tarayıcı böyle bir isteğe izin vermez.
- Hatalı bilgi ve kilit yanıtları ProblemDetails biçimindedir; mobil
  uygulama `title` metnini kullanıcıya gösterir:

```json
{ "title": "E-posta veya şifre hatalı.", "status": 401 }
```

- Kayıt hataları ModelState biçimindedir (`errors.Email`,
  `errors.Password`, `errors.ConfirmPassword`, `errors.DisplayName`).
  Identity parola kuralı hataları `Password` alanına yazılır.
- Çıkış diğer yazma istekleri gibi `RequestVerificationToken` başlığı
  ister. Mobil uygulama çıkışta sunucuya ulaşamasa veya oturumun süresi
  zaten dolmuş olsa da (401) telefondaki oturumu kapatır; bu durumda
  "oturum süresi doldu" uyarısı gösterilmez.

API isteklerinde oturum bulunmuyorsa 401, yetkilendirme başarısızsa 403 döndürülür. Başka kullanıcıya ait erişilemeyen kıyafet kayıtlarında 404 döndürülür.

Parola en az 8 karakter, bir büyük harf, bir küçük harf ve bir rakam içermelidir. Beş başarısız giriş sonrasında hesap beş dakika süreyle kilitlenir.

Oturum çerezi 60 dakikalık kayan süreye sahiptir ve kalıcı değildir.

Normal kullanıcı yalnızca kendi kıyafetlerini yönetebilir. Admin rolündeki kullanıcı tüm kıyafetleri yönetebilir.

POST, PUT ve DELETE API işlemlerinde antiforgery token kullanılmalıdır.

### Hesap bilgisi (6. hafta)

`GET /api/account/me` (`[Authorize]`):

```json
{
  "id": 1,
  "displayName": "Can Özdüzen",
  "email": "can@ornek.com",
  "profileImageUrl": null,
  "roles": ["User"],
  "isAdmin": false
}
```

Mobil uygulama Yönetim sekmesini `isAdmin` / `roles` bilgisine göre
gösterir. Bu yalnızca arayüz kolaylığıdır; yetki kontrolü sunucudadır.

### 401, 403 ve oturum süresi (6. hafta)

| Durum | Mobil davranış |
|---|---|
| Oturum açıkken 401 | Oturum kapatılır, açık ekranlar kapanır, "Oturumunun süresi doldu" ile giriş ekranı |
| Oturum yokken 401 / girişe 302 | "Giriş yapman gerekiyor" + Giriş yap |
| 403 | "Bu işlem için yetkin yok." |
| 409 | Sunucunun ProblemDetails `detail` / `title` mesajı |

### HTTPS (gerçek kullanım)

- Backend: Development dışında HSTS ve HTTPS yönlendirmesi açıktır; oturum
  çerezi `CookieSecurePolicy.Always` ile yalnızca HTTPS üzerinden
  gönderilir. Geliştirmede (`http` profili, port 5038) emülatörün
  bağlanabilmesi için istek türüne göre ayarlanır.
- Mobil: Yayın (release) sürümünde `API_BASE_URL` `https://` ile
  başlamalıdır; aksi hâlde `ApiAyarlari.adresiDogrula` uygulama açılırken
  hata verir. Android `network_security_config.xml` düz HTTP'ye yalnızca
  `10.0.2.2`, `localhost` ve `127.0.0.1` için izin verir; iOS ATS yalnızca
  yerel ağa (`NSAllowsLocalNetworking`) izin verir.

### Oturum bilgisinin saklanması (flutter_secure_storage değerlendirmesi)

Oturum çerezi yalnızca bellekte tutulur. Backend çerezi kalıcı değildir ve
60 dakikalık kayan süreye sahiptir; uygulama yeniden açıldığında kullanıcıdan
tekrar giriş istenir. Bu yüzden 6. haftada `flutter_secure_storage`
eklenmedi. "Beni hatırla" (kalıcı çerez) eklenirse çerez
`flutter_secure_storage` (iOS Keychain, Android Keystore) ile saklanmalı,
`SharedPreferences` gibi düz depolama kullanılmamalıdır.


## Kıyafet (ClothingItem)

`GET /api/clothingitems` yanıtındaki alanlar (`ClothingItemsApiController.GetAll`).
ASP.NET Core JSON alan adlarını **camelCase** üretir.

| JSON alanı   | Dart tipi  | Zorunlu | Not |
|--------------|------------|---------|-----|
| `id`         | `int`      | Evet    | |
| `name`       | `String`   | Evet    | 3–80 karakter |
| `category`   | `String`   | Evet    | Kategori adı (ör. "Üst Giyim") |
| `categoryId` | `int?`     | Hayır   | Categories tablosuna yabancı anahtar |
| `color`      | `String`   | Evet    | En fazla 30 karakter |
| `season`     | `String`   | Evet    | İlkbahar, Yaz, Sonbahar, Kış, Dört Mevsim |
| `style`      | `String`   | Evet    | Günlük, Spor, Klasik, Resmi |
| `imageUrl`   | `String?`  | Hayır   | Göreli adres (`/uploads/clothing/...`). Mobil taban adresle birleştirir |
| `userId`     | `int?`     | Hayır   | Kaydın sahibi |

Normal kullanıcı yalnızca kendi kıyafetlerini görür, Admin hepsini görür.
Yeni kayıt olan kullanıcının listesi boş gelir.

Örnek yanıt:

```json
[
  {
    "id": 4,
    "name": "Siyah Deri Ceket",
    "category": "Dış Giyim",
    "categoryId": 4,
    "color": "Siyah",
    "season": "Sonbahar",
    "style": "Klasik",
    "imageUrl": "/uploads/clothing/3/ceket.jpg",
    "userId": 3
  }
]
```

## Kategori (Category)

| JSON alanı | Dart tipi | Not |
|------------|-----------|-----|
| `id`       | `int`     | 1: Üst Giyim, 2: Alt Giyim, 3: Ayakkabı, 4: Dış Giyim, 5: Aksesuar |
| `name`     | `String`  | Benzersiz |
| `itemCount`| `int?`    | Kategorideki kıyafet sayısı (6. hafta) |

6. haftada `CategoriesApiController` eklendi:

| Metot | Yol | Yetki | Yanıt |
|---|---|---|---|
| GET | `/api/categories` | Giriş yapmış herkes | 200 + liste (`itemCount` ile) |
| POST | `/api/categories` | Admin + antiforgery | 201 / 400 (ad 2–50 karakter, benzersiz) / 403 |
| PUT | `/api/categories/{id}` | Admin + antiforgery | 204 / 400 / 403 / 404 |
| DELETE | `/api/categories/{id}` | Admin + antiforgery | 204 / 403 / 404 / 409 (kategoride kıyafet var) |

Gövde: `{ "name": "Çanta" }`. Ad değişince o kategorideki kıyafetlerin
`Category` metni de güncellenir. Mobil form `/api/categories` listesini
esas alır: boş liste gelirse sabit kategorilere dönülmez, "Henüz kategori
tanımlanmamış" uyarısı gösterilir. Yalnızca kategori API'si olmayan eski
bir backend'de (404) tohum verisindeki 5 kategori kullanılır.

## Uç noktalar

| Metot  | Yol                                     | Başarılı yanıt  | Mobilde kullanım |
|--------|-----------------------------------------|-----------------|------------------|
| GET    | `/api/clothingitems`                    | 200 + liste     | Gardırobum listesi (4. hafta) ✅ |
| GET    | `/api/clothingitems/{id}`               | 200 / 404       | Kıyafet detayı (5. hafta) ✅ |
| GET    | `/api/clothingitems/antiforgery-token`  | 200 `{ requestToken }` | POST/PUT/DELETE öncesi (5. hafta) ✅ |
| POST   | `/api/clothingitems`                    | 201 / 400       | Kıyafet ekleme (5. hafta) ✅ |
| PUT    | `/api/clothingitems/{id}`               | 204 / 400 / 404 | Kıyafet düzenleme (5. hafta) ✅ |
| DELETE | `/api/clothingitems/{id}`               | 204 / 404       | Kıyafet silme (5. hafta) ✅ |
| POST   | `/api/clothingitems/{id}/image`         | 200 + kıyafet / 400 / 404 | Fotoğraf yükleme (6. hafta) ✅ |
| GET    | `/api/account/me`                       | 200 / 401       | Profil ve rol (6. hafta) ✅ |
| GET/POST/PUT/DELETE | `/api/categories`          | bkz. Kategori   | Yönetim paneli (6. hafta) ✅ |

Hepsi `[Authorize]` ile korunur. POST, PUT ve DELETE
`[ValidateAntiForgeryToken]` ister. Mobil uygulama anahtarı
`antiforgery-token` adresinden alır ve `RequestVerificationToken` başlığıyla
gönderir. Anahtar oturuma bağlıdır; giriş/çıkışta yenilenir. Sunucu anahtarı
reddederse (`errors` alanı olmayan 400) yeni anahtarla bir kez daha denenir.

İstek gövdesi (`ClothingItemApiRequest`):

```json
{
  "name": "Yeşil Kazak",
  "categoryId": 1,
  "color": "Yeşil",
  "season": "Kış",
  "style": "Günlük",
  "imageUrl": null
}
```

Kategori adı gönderilmez, sunucu `categoryId` ile bulur.

**Görsel sahiplik doğrulaması (6. hafta):** Yerel bir fotoğraf adresi
(`/uploads/clothing/{kullanıcı}/...`) yalnızca kıyafetin sahibinin
klasöründeki ve sunucuda gerçekten bulunan bir dosyayı gösterebilir
(Admin başka bir kullanıcının kaydını düzenlerken de sahip esas alınır).
Değiştirilmeyen mevcut adres ve harici `http`/`https` adresleri kabul
edilir. Aksi hâlde 400 ve `errors.ImageUrl`: "Bu görsel adresi
kullanılamaz. Fotoğrafı uygulamadan yükleyiniz." Mobil uygulama
fotoğrafları yalnızca yükleme uç noktasıyla eklediği için bu kurala
takılmaz. Düzenlemede
`imageUrl` sunucunun sakladığı göreli biçimde (`/uploads/...`) geri
gönderilir.

Backend `ImageUrl` alanını `[ClothingImageUrl]` kuralıyla doğrular. Kabul
edilenler: sunucunun kendi `/uploads/clothing/{kullanıcı}/{dosya}.jpg|jpeg|png|webp`
adresleri ve harici `http`/`https` adresleri. Önceki `[Url]` kuralı göreli
adresleri reddettiği için fotoğraflı kayıt düzenlenince 400 alınıyordu; bu
sorun 30 Kasım'da backend'de giderildi.

Doğrulama hatası (400, ProblemDetails):

```json
{
  "title": "One or more validation errors occurred.",
  "status": 400,
  "errors": {
    "Name": ["Kıyafet adı zorunludur."],
    "CategoryId": ["Geçerli bir kategori seçiniz."]
  }
}
```

Mobil formda aynı kurallar (`lib/logic/form_dogrulama.dart`) istek
gönderilmeden önce de uygulanır.

## Fotoğraf yükleme (6. hafta)

- Uç nokta: `POST /api/clothingitems/{id}/image`, `multipart/form-data`,
  dosya alanı adı `file`. `[Authorize]` ve antiforgery ister.
- Sunucu web formundaki `LocalImageStorage` ile aynı kontrolleri yapar
  (jpg, jpeg, png, webp; en fazla 5 MB), dosyayı
  `/uploads/clothing/{sahip}/{rastgele}.{uzantı}` altına kaydeder, eski
  fotoğrafı siler ve güncel kıyafet JSON'unu döner.
- Mobil: `image_picker` ile galeriden seçilir (en fazla 1600 px, kalite 85),
  formda önizlenir; kıyafet kaydedildikten sonra yüklenir. Yükleme başarısız
  olursa kıyafet yine kaydedilir ve kullanıcıya bildirilir.
- iOS `Info.plist`: `NSPhotoLibraryUsageDescription`. Android'de galeri
  seçimi için ek izin gerekmez (sistem fotoğraf seçicisi).

## Geliştirme ortamında taban adres

| Çalıştırılan yer | Taban adres |
|------------------|-------------|
| iOS Simulator    | `http://localhost:5038` |
| Android emülatörü| `http://10.0.2.2:5038` (emülatör için host makinenin adresi) |

Gerçek telefonda: `--dart-define=API_BASE_URL=http://<bilgisayar-IP>:5038`
(bu durumda backend'in `--urls http://0.0.0.0:5038` ile başlatılması gerekir).

Port, web projesindeki `Properties/launchSettings.json` içindeki `http`
profilinden alınmıştır. Taban adreste gizli anahtar bulunmaz.

## Mobil tarafın eksik/bozuk veriye davranışı

| Durum | Mobil uygulamanın davranışı |
|-------|-----------------------------|
| `id` veya `name` eksik / bozuk | Kayıt atlanır, diğerleri gösterilir |
| `color`, `season`, `style`, `category` eksik | "Belirtilmemiş" gösterilir |
| `imageUrl` boş veya `null` | Kategori ikonu gösterilir |
| `imageUrl` göreli | Taban adresle birleştirilir |
| Sayı alanı metin olarak gelir (`"5"`) | Sayıya çevrilir |
| Yanıt liste değil / geçersiz JSON | "Sunucudan gelen veri okunamadı" + Tekrar dene |
| 401 veya giriş sayfasına 302 | Oturum açıksa giriş ekranına dönülür, değilse "Giriş yapman gerekiyor" + **Giriş yap** |
| 403 / 409 | Yetki / çakışma mesajı |
| 404, 5xx | Duruma özel mesaj + Tekrar dene |
| 8 sn içinde yanıt yok | Zaman aşımı mesajı + Tekrar dene |

## Web ekibine sorulanlar (backend koduna göre cevaplandı)

- [x] **JSON alan adları camelCase mi?** Evet. Anonim nesne `System.Text.Json`
  varsayılanıyla camelCase döner (`id`, `name`, `categoryId`...).
- [x] **Liste yanıtında `category` adı da dönüyor mu?** Evet, hem `category`
  hem `categoryId` dönüyor.
- [x] **`/api/categories` uç noktası eklenecek mi?** 6. haftada eklendi
  (`CategoriesApiController`). Listeleme herkese, değişiklik yalnızca
  Admin'e açık.
- [x] **Geliştirmede HTTP (5038) açık mı?** Evet. `http` profili
  `http://localhost:5038` adresini dinliyor. `https` profiliyle
  çalıştırılırsa HTTP istekleri 7174'e yönlendirilir, bu yüzden mobil test
  için `http` profili kullanılmalı.
- [x] **Mobil giriş nasıl yapılacak?** 6. haftada JSON hesap API'si eklendi
  (`POST /api/account/login`, `register`, `logout`). Mobil uygulama artık
  HTML formu ayrıştırmıyor; oturum yine Identity çerezi. JWT bu plan
  kapsamında gerekmediği için kullanılmadı.

## 7. hafta web servis sözleşmesi: Stil asistanı

Mobil stil asistanı arayüzü bu web değişikliği kapsamında eklenmemiştir. Aynı sunucu uç noktası ileride mobil istemciden kullanılabilir.

- GET `/api/styleassistant/antiforgery-token` (oturum zorunlu): `{"requestToken":"..."}`.
- POST `/api/styleassistant/recommend` (Identity çerezi + `RequestVerificationToken` başlığı):
  ```json
  {
    "prompt": "Soğuk bir günde toplantıya gideceğim.",
    "occasion": "auto",
    "climate": "auto",
    "city": null,
    "selectedIds": [],
    "allowExternalAi": false
  }
  ```
- `occasion`: auto/casual/formal/sport; `climate`: auto/warm/mild/cold.
- `selectedIds`: boş ise ilk 120 kişisel kıyafet; en çok 30 farklı ID gönderilebilir. Başka kullanıcının kaydı reddedilir.
- `allowExternalAi` yalnız açık kullanıcı onayıyla true olmalıdır; kişisel bilgi, fotoğraf, kıyafet adı, hesap bilgisi ve şehir alanı AI sağlayıcısına gönderilmez; talep metni ve kıyafet ID/etiketleri gönderilir. Şehir verilirse Open-Meteo'ya şehir ve yaklaşık koordinatı iletilir.
- 200: `source` (local/ai), `message`, `occasion`, `climate`, `weather` (null veya location/temperatureC), `items` (id/name/category/color/season/style/imageUrl), `missingCategories`, `warnings`.
- 400: doğrulama, sahiplik/seçim veya CSRF hatası; 401: oturum yok; 429: dakika başına istek sınırı.


### Stil sohbeti (web mesaj arayüzü)

`POST /api/styleassistant/chat`: Identity çerezi + antiforgery başlığı. Örnek:

```json
{
  "message": "Daha spor olsun",
  "history": [
    {"role":"user","text":"Soğuk havada kombin öner","itemIds":[]},
    {"role":"assistant","text":"Şu parçaları seçtim.","itemIds":[5,9]}
  ],
  "allowExternalAi": false
}
```

En çok dört tam kullanıcı/asistan turu. Cevap `source`, `message`, `intent`, `items`, `weather`, `missingCategories` ve `warnings` içerir. Kartlar yalnız geçerli kişisel gardırop ID'leridir. Kullanıcı açık onay verirse mesaj ve önceki turlar OpenAI'ye iletilir; fotoğraf, kullanıcı profili ve kıyafet adı ayrıca gönderilmez. Mobil sohbet ekranı henüz eklenmedi.

### Stil sohbeti katalog/web/kombin uzantısı

`intent`: `catalog` (tüm eşleşen kişisel kayıtlar), `saved` (kayıtlı kombinler), `web` (kaynaklı araştırma), `save` (kaydetme onayı), `outfit` veya `advice`.
`source`: `local`, `ai`, `catalog`, `weather`, `web`. `savedOutfits` varsa id/name/items dizisi; `citations` varsa start/end/url/title dizisi. Hava nesnesi isteğe bağlı date/minC/maxC/rainProbability/condition alanlarıyla genişletildi.
Geçmişteki assistant turuna isteğe bağlı `intent` eklenebilir; sadece kombin önerisinin (outfit/save) parça ID'leri kaydetme doğrulamasında kullanılır.

POST `/api/styleassistant/save-outfit`: oturum + antiforgery gerektirir.

```json
{"name":"Toplantı kombinim","itemIds":[5,9,11]}
```

201: id/name/items; 400: isim/seçim/sahiplik/antiforgery hatası; 401: oturum yok; 429: limit. Kombinlerim ekranı aynı veritabanı kayıtlarını gösterir. Kaydetme için 2–30 benzersiz, kullanıcıya ait kıyafet gereklidir. AI web araması yalnız kullanıcı açık onay verdiğinde ve web talebi olduğunda çağrılır. Son mesaj dış servise iletilir; kıyafet listesi ve geçmiş gönderilmez.

## 8. hafta – Kombin, stil asistanı ve sanal deneme

Bütün aşağıdaki uç noktalar oturum çerezi ister. POST/PUT/DELETE isteklerinde mevcut `RequestVerificationToken` kullanılır.

| Yöntem | Adres | Sonuç |
|---|---|---|
| GET | /api/outfits | Kullanıcıya ait kombin dizisi (id, name, description, createdAt, items) |
| POST | /api/outfits | name, description?, itemIds (2–30 farklı, sahibine ait parça); 201 |
| GET/PUT/DELETE | /api/outfits/{id} | Kendi kombininin detayı/güncellemesi/silmesi |
| POST | /api/styleassistant/chat | message, history, allowExternalAi; 200 öneri |
| GET | /api/tryon/catalog | configured, maxPieces (10), clothes, outfits; available ve unavailableReason uygunluk alanları |
| GET | /api/tryon/profile | Yalnız oturum sahibinin profil ölçüleri ve kayıt durumu; fotoğraf baytları dönmez |
| POST | /api/tryon/profile | multipart front, side, back, heightCm, chestCm, waistCm, hipCm, consent=true; fotoğraflar sunucuda şifreli saklanır |
| DELETE | /api/tryon/profile | Yalnız sahibinin kişisel deneme profilini siler; 204 |
| POST | /api/tryon | multipart photo VEYA useSavedProfile=true, consent=true, clothingItemId VEYA outfitId; 202 |
| GET | /api/tryon | Özel deneme kayıtları |
| GET | /api/tryon/{id} | Pending/Processing/Succeeded/Failed |
| GET | /api/tryon/{id}/image | Yalnız sahibi için JPEG, cache kapalı |
| DELETE | /api/tryon/{id} | Denemeyi ve sonucu siler; 204 |

Sanal deneme profili görüntüleri `wwwroot` dışında Data Protection ile şifrelenerek tutulur. Kayıtlı profil ile bir deneme başlatıldığında ön/yan/arka görüntüler ve ölçüler seçilen görsel sağlayıcısına tekrar gönderilir; her deneme için kullanıcı onayı gerekir. Web arayüzündeki **Sanal Podyumum** sayfası özel sonuç arşividir. Görsel sağlayıcı 2D çıktı üretir; 3D ağ/mesh modeli bu API sözleşmesinde yer almaz.

Sanal deneme 2–10 parçalı kombinleri (veya tek kıyafeti) kabul eder. `unavailableReason` seçim uygun değilse nedenini açıklar. Kıyafet görüntüleri eski API'deki göreli /uploads adresleriyle gelir. Sanal deneme sonucu çerezli istekle alınır; genel resim klasöründe değildir. Oturum yoksa 401, yabancı kayıt 404, onay/format hatası 400, kuyruk dolu 409, hız sınırı 429. Ağ kesintisinde tekrar dene/yenile; belirsiz gönderim hatasında tekrar göndermeden geçmişi kontrol et. Fiziksel cihaz ve web istemcisi aynı sunucuya bağlanmalıdır. Fotoğraf verisi yalnız açık onayla dış sağlayıcıya gönderilir. API anahtarı yalnız backend'de bulunur.

### Kalıcı sohbet arşivi — web arayüzü için yeni JSON API

Oturum zorunludur; tüm yazma/silme işlemlerinde mevcut RequestVerificationToken kullanılmalıdır.
Yalnız oturumdaki kullanıcıya ait konuşmalar bulunur. Eski `POST /api/styleassistant/chat` stateless API değişmeden çalışır.

| İşlem | Endpoint | Veri / durum |
|---|---|---|
| Liste | GET /api/styleassistant/conversations | id, title, updatedAt listesi |
| Aç | GET /api/styleassistant/conversations/{id} | İsim, güncelleme zamanı, exchanges (message, answer, createdAt) |
| İlk mesaj | POST /api/styleassistant/conversations | message, allowExternalAi → 201, conversation ve answer |
| Sürdür | POST /api/styleassistant/conversations/{id}/messages | message, allowExternalAi → 200, conversation ve answer; geçmiş sunucudan |
| Adlandır | PUT /api/styleassistant/conversations/{id} | title → 200 |
| Sil | DELETE /api/styleassistant/conversations/{id} | 204 |

Başka kullanıcıya ait kimlik 404; eşzamanlı değişiklik ya da arşiv sınırı 409; oturumsuz 401. Yeni/yeniden açılan konuşmada harici AI onayı web istemcisinde kapalıdır. Flutter arşivi ilk mesajdan önce seçilebilir. Konuşma açıldığında dış AI izni sıfırlanır.

### iOS uyum güncellemesi

- Profil önizlemesi GET /api/tryon/profile/front üzerinden yetkili JPEG olarak okunur. Profil kaydında updateFaceArea=true ile faceX, faceY, faceWidth ve faceHeight on binde bir koordinatlardır. Bu dört alan olmadan updateFaceArea=true seçimi temizler.
- GET /api/posts?page=N yanıtı posts, page ve more içerir. GET /api/posts/{id}?page=N post, pieces, comments, commentPage ve moreComments döndürür. POST /api/posts için outfitId ve text gönderilir. Beğeni PUT ve DELETE /api/posts/{id}/like ile yönetilir. Görsel /Social/Photo/{id}?pieceId= adresinden oturumla alınır.
- MVC ekranları /ClothingItems/Create, /ClothingItems/CreateBatch, /Social/Mine, /SocialModeration ve /TryOn/Podium yollarını kullanır. Podyum /api/tryon/{id}/3d üzerinden durum, başlatma ve silmeyi, /model alt yolundan GLB indirmeyi yönetir. Sunucu yetkisi ve açık onay korunur.
