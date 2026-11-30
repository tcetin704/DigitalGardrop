# Mobil – Web API Sözleşmesi

> **Durum (4. hafta, güncellendi):** Web ekibinin yazdığı
> `ClothingItemsApiController` ve `AccountController` incelenerek bu belge
> gerçek backend'e göre güncellendi. Flutter uygulaması SQL Server'a doğrudan
> bağlanmaz, yalnızca bu REST API'yi kullanır.


## Kimlik doğrulama (ASP.NET Core Identity)

Backend, ASP.NET Core Identity altyapısını kullanmaktadır. Kullanıcı yönetimi UserManager, SignInManager ve RoleManager servisleri üzerinden gerçekleştirilir.

Giriş ve kayıt MVC formlarıyla yapılır. Mobil uygulama, başarılı giriş sonrasında `DigitalGardrop.Identity` oturum çerezini kullanır.

| İstek | Beklenen yanıt |
|---|---|
| GET /Account/Login | 200 ve antiforgery token |
| POST /Account/Login | Başarılı girişte 302 ve oturum çerezi |
| GET /Account/Register | 200 ve kayıt formu |
| POST /Account/Register | Başarılı kayıtta 302 |
| GET /api/clothingitems | 200 ve JSON liste |

API isteklerinde oturum bulunmuyorsa 401, yetkilendirme başarısızsa 403 döndürülür. Başka kullanıcıya ait erişilemeyen kıyafet kayıtlarında 404 döndürülür.

Parola en az 8 karakter, bir büyük harf, bir küçük harf ve bir rakam içermelidir. Beş başarısız giriş sonrasında hesap beş dakika süreyle kilitlenir.

Oturum çerezi 60 dakikalık kayan süreye sahiptir ve kalıcı değildir.

Normal kullanıcı yalnızca kendi kıyafetlerini yönetebilir. Admin rolündeki kullanıcı tüm kıyafetleri yönetebilir.

POST, PUT ve DELETE API işlemlerinde antiforgery token kullanılmalıdır.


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

Backend'de **`/api/categories` uç noktası yok**. Gardırobum ekranındaki
kategori çipleri gelen kıyafetlerin `category` alanından üretilir
(`filtreKategorileri`). 5. haftadaki ekleme/düzenleme formu önce
`/api/categories` adresini dener. 404 gelirse veritabanı tohum verisindeki
5 kategoriyi (`lib/data/secenekler.dart`) kullanır. Uç nokta eklendiğinde
form otomatik olarak gerçek listeye geçer.

## Uç noktalar

| Metot  | Yol                                     | Başarılı yanıt  | Mobilde kullanım |
|--------|-----------------------------------------|-----------------|------------------|
| GET    | `/api/clothingitems`                    | 200 + liste     | Gardırobum listesi (4. hafta) ✅ |
| GET    | `/api/clothingitems/{id}`               | 200 / 404       | Kıyafet detayı (5. hafta) ✅ |
| GET    | `/api/clothingitems/antiforgery-token`  | 200 `{ requestToken }` | POST/PUT/DELETE öncesi (5. hafta) ✅ |
| POST   | `/api/clothingitems`                    | 201 / 400       | Kıyafet ekleme (5. hafta) ✅ |
| PUT    | `/api/clothingitems/{id}`               | 204 / 400 / 404 | Kıyafet düzenleme (5. hafta) ✅ |
| DELETE | `/api/clothingitems/{id}`               | 204 / 404       | Kıyafet silme (5. hafta) ✅ |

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

Kategori adı gönderilmez, sunucu `categoryId` ile bulur. Düzenlemede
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

## Fotoğraf yükleme (image_picker değerlendirmesi)

- Web projesinde fotoğraf yükleme yalnızca MVC formunda
  (`LocalImageStorage`, `/uploads/clothing/{kullanıcı}/...`) var.
  `ClothingItemApiRequest` yalnızca `imageUrl` metni alıyor, dosya kabul eden
  bir API uç noktası yok.
- Mobilde fotoğraf seçmek için `image_picker` paketi uygun. Ancak seçilen
  dosyayı gönderecek bir uç nokta olmadan kullanılamaz.
- Gereken backend işi: `multipart/form-data` kabul eden, web formuyla aynı
  boyut ve tür kontrollerini yapan bir uç nokta, ör.
  `POST /api/clothingitems/{id}/image`. Ardından mobilde `image_picker`,
  iOS `NSPhotoLibraryUsageDescription` / `NSCameraUsageDescription` izin
  metinleri ve `http.MultipartRequest` eklenecek.
- 5. haftada mobil uygulama mevcut fotoğrafları liste kartlarında ve
  detayda gösterir, düzenlemede korur.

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
| 401 veya giriş sayfasına 302 | "Giriş yapman gerekiyor" + **Giriş yap** |
| 404, 5xx | Duruma özel mesaj + Tekrar dene |
| 8 sn içinde yanıt yok | Zaman aşımı mesajı + Tekrar dene |

## Web ekibine sorulanlar (backend koduna göre cevaplandı)

- [x] **JSON alan adları camelCase mi?** Evet. Anonim nesne `System.Text.Json`
  varsayılanıyla camelCase döner (`id`, `name`, `categoryId`...).
- [x] **Liste yanıtında `category` adı da dönüyor mu?** Evet, hem `category`
  hem `categoryId` dönüyor.
- [x] **`/api/categories` uç noktası eklenecek mi?** Şu an yok ve web
  planında ayrı bir haftası tanımlı değil (teknoloji tablosunda "planlanan").
  Gardırobum çipleri kategorileri kıyafet listesinden üretiyor. 5. hafta
  formu önce `/api/categories` adresini deniyor, 404'te tohum verisindeki
  5 kategoriyi kullanıyor.
- [x] **Geliştirmede HTTP (5038) açık mı?** Evet. `http` profili
  `http://localhost:5038` adresini dinliyor. `https` profiliyle
  çalıştırılırsa HTTP istekleri 7174'e yönlendirilir, bu yüzden mobil test
  için `http` profili kullanılmalı.
- [x] **Mobil giriş nasıl yapılacak?** Ayrı bir token uç noktası yok. Mobil
  uygulama `/Account/Login` formunu antiforgery anahtarıyla gönderip oturum
  çerezini kullanıyor. *Öneri:* İleride `POST /api/auth/login` gibi bir JSON
  uç noktası eklenirse mobil tarafta yalnızca `OturumServisi` değişir.
