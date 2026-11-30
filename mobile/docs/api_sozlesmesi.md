# Mobil – Web API Sözleşmesi

> **Durum (4. hafta, güncellendi):** Web ekibinin yazdığı
> `ClothingItemsApiController` ve `AccountController` incelenerek bu belge
> gerçek backend'e göre güncellendi. Flutter uygulaması SQL Server'a doğrudan
> bağlanmaz, yalnızca bu REST API'yi kullanır.

## Kimlik doğrulama (çerez tabanlı)

Backend ayrı bir JSON giriş uç noktası sunmaz. Giriş ve kayıt MVC formlarıyla
yapılır, oturum `DigitalGardrop.Auth` çereziyle tutulur. Mobil uygulama aynı
formları kullanır (`lib/services/oturum_servisi.dart`):

| Adım | İstek | Beklenen yanıt |
|------|-------|----------------|
| 1 | `GET /Account/Login` | 200, HTML içinde gizli `__RequestVerificationToken` alanı + antiforgery çerezi |
| 2 | `POST /Account/Login` (form: `Email`, `Password`, `__RequestVerificationToken`) | Başarılı: **302** + `DigitalGardrop.Auth` çerezi. Hatalı bilgi: **200** (form tekrar gösterilir) |
| 3 | `GET /api/clothingitems` (çerezle) | 200 + JSON liste |

Kayıt da aynı yolla yapılır: `GET` ve ardından `POST /Account/Register`.
Form alanları `DisplayName`, `Email`, `Password`, `ConfirmPassword` ve
`__RequestVerificationToken`. Başarılı kayıtta 302 ile giriş sayfasına
yönlendirilir.

**Oturum yoksa:** API isteğinde `X-Requested-With: XMLHttpRequest` başlığı
gönderildiğinde backend **401** döner. Başlık gönderilmezse 302 ile
`/Account/Login` adresine yönlendirir. Mobil uygulama başlığı gönderir ve
yönlendirmeyi takip etmez; iki durumu da "giriş gerekli" olarak gösterir.

Çerez 60 dakika geçerlidir (kayan süre) ve kalıcı değildir. Uygulama
kapanınca tekrar giriş gerekir.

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

Backend'de **`/api/categories` uç noktası yok**. Mobil uygulama bu adresi
çağırmaz. Kategori çipleri gelen kıyafetlerin `category` alanından üretilir
(`filtreKategorileri`). `Category` sınıfı ileride uç nokta eklenirse
kullanılmak üzere modellenmiştir.

## Uç noktalar

| Metot  | Yol                                     | Başarılı yanıt  | Mobilde kullanım |
|--------|-----------------------------------------|-----------------|------------------|
| GET    | `/api/clothingitems`                    | 200 + liste     | Gardırobum listesi (4. hafta) ✅ |
| GET    | `/api/clothingitems/{id}`               | 200 / 404       | Kıyafet detayı (5. hafta) |
| GET    | `/api/clothingitems/antiforgery-token`  | 200 `{ requestToken }` | POST/PUT öncesi (5. hafta) |
| POST   | `/api/clothingitems`                    | 201 / 400       | Kıyafet ekleme (5. hafta) |
| PUT    | `/api/clothingitems/{id}`               | 204 / 400 / 404 | Kıyafet düzenleme (5. hafta) |
| DELETE | `/api/clothingitems/{id}`               | 204 / 404       | Kıyafet silme (5. hafta) |

Hepsi `[Authorize]` ile korunur. POST ve PUT `[ValidateAntiForgeryToken]`
ister. 5. haftada önce `antiforgery-token` alınacak ve
`RequestVerificationToken` başlığıyla gönderilecek (ASP.NET Core varsayılan
başlık adı). İstek gövdesi `ClothingItemApiRequest`: `name`, `categoryId`,
`color`, `season`, `style`, `imageUrl`.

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
- [x] **`/api/categories` uç noktası eklenecek mi?** Şu an yok. Mobil
  uygulama bu adresi çağırmıyor, kategorileri kıyafet listesinden üretiyor.
- [x] **Geliştirmede HTTP (5038) açık mı?** Evet. `http` profili
  `http://localhost:5038` adresini dinliyor. `https` profiliyle
  çalıştırılırsa HTTP istekleri 7174'e yönlendirilir, bu yüzden mobil test
  için `http` profili kullanılmalı.
- [x] **Mobil giriş nasıl yapılacak?** Ayrı bir token uç noktası yok. Mobil
  uygulama `/Account/Login` formunu antiforgery anahtarıyla gönderip oturum
  çerezini kullanıyor. *Öneri:* İleride `POST /api/auth/login` gibi bir JSON
  uç noktası eklenirse mobil tarafta yalnızca `OturumServisi` değişir.
