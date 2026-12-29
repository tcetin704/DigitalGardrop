## 9. hafta · Final kontrolü

Windows'ta Flutter 3.47.6, Dart 3.13.5 ve Pixel 7 Android emülatörüyle doğrulandı. Paket sürümü 1.0.1+2. Aşağıdaki eski kurulum notları önceki haftaların ortamlarına aittir.

1. ASP.NET projesinde SQL Server için `ConnectionStrings:DefaultConnection` değerini User Secrets üzerinden ayarlayın. `Database:Provider` değeri SqlServer olmalı. Yeni test veritabanında `dotnet ef migrations list` ve `dotnet ef database update` çalıştırın. Ardından `dotnet run --no-launch-profile --urls http://127.0.0.1:5038` ile API'yi başlatın.
2. Bu klasörde aşağıdaki komutları kullanın. Emülatör kimliğini flutter devices çıktısıyla eşleştirin.

```sh
flutter --version
flutter pub get
flutter analyze
flutter test
flutter devices
flutter run -d emulator-5554 --dart-define=API_BASE_URL=http://10.0.2.2:5038
```

Android emülatöründe 10.0.2.2 geliştirme bilgisayarına gider. Bu çekim için port 51908 kullanıldı. Mac üzerinde iOS Simulator ve aynı Mac'te çalışan API için 127.0.0.1 kullanın. Fiziksel cihaz için erişilebilir bir HTTPS adresi gerekir. Uygulama içinde SQL bağlantısı, servis anahtarı veya sabit yönetici parolası bulunmamalıdır.

3. Gerçek sunucuda hesapla giriş yapıp kategori listesini açın. Geçici ürün ekleyin, arayın, düzenleyin ve silin. Kullanıcıda Yönetim sekmesinin gizli, yöneticide görünür olduğunu doğrulayın.
4. `test/hafta9_test.dart` dar, yatay ve tablet yerleşimlerini sınar. `tool/yerel_api_test.dart` yalnızca ayrılmış 51987 test sunucusunda veri oluşturur. Ana çalışma klasöründe `python Hafta09/kontrol.py` ile çalıştırılır. Test veritabanı kurulumu ve sınırlamalar Hafta09/RAPOR.md dosyasındadır.

## 8. hafta · iOS

[Stüdyo, yerel API ve test kılavuzu](docs/hafta8_ios.md)

# Dijital Gardırop – Flutter Mobil Uygulaması

BLM4587 iOS ile Mobil Uygulama Geliştirme I dersi kapsamında geliştirilen
Dijital Gardırop platformunun Flutter istemcisi. Proje deponun `mobile/`
klasöründedir. Ortak backend ve veritabanı web projesiyle
(`../DigitalGardrop_web`) paylaşılır. Flutter uygulaması SQL Server'a doğrudan
bağlanmaz, verileri JSON/HTTP üzerinden Web API'den alır.

## Doğrulanan geliştirme ortamı

| Bileşen | Sürüm |
|---------|-------|
| İşletim sistemi | macOS 15.1.1 (Apple Silicon, arm64) |
| Flutter | 3.47.9 (stable) |
| Dart | 3.13.7 |
| DevTools | 2.60.0 |
| Xcode | 16.1 (iOS Simulator: iPhone 16 Pro, iOS 18.1) |
| CocoaPods | 1.16.2 |
| Android SDK | 36.0.0 (emülatör: Medium Phone API 37.0) |
| `flutter doctor` | Tüm maddeler ✓, "No issues found!" |

> 1. haftadaki Windows kurulumu Taha Çetin tarafından yapılmıştır. Windows'a
> özgü kurulum notları ve hataları kendisi tarafından bu bölüme eklenecektir.

## Kurulum (macOS)

```bash
brew install --cask flutter        # Flutter SDK (stable)
flutter --version
flutter doctor                     # eksikleri listeler
brew install cocoapods             # iOS bağımlılıkları için
```

- **iOS:** App Store'dan Xcode kurulur, Xcode → Settings → Components
  bölümünden iOS Simulator indirilir.
- **Android:** Android Studio → SDK Manager (SDK, cmdline-tools,
  platform-tools) ve Device Manager ile emülatör oluşturulur. Lisanslar için
  `flutter doctor --android-licenses` çalıştırılır.
- Kurulumun doğrulanması: `flutter devices` çıktısında simülatör veya
  emülatör listelenmelidir.

## Çalıştırma

```bash
cd mobile
flutter pub get
flutter analyze        # statik analiz
flutter test           # birim ve widget testleri
```

**iOS Simulator:**

```bash
xcrun simctl boot "iPhone 16 Pro" 2>/dev/null
xcrun simctl bootstatus "iPhone 16 Pro"   # açılana kadar bekler
open -a Simulator
flutter run -d "iPhone 16 Pro"
```

**Android emülatörü:**

```bash
flutter emulators --launch Medium_Phone_API_37.0
flutter devices                            # ör. emulator-5554
flutter run -d emulator-5554
```

## Kurulumda görülen ve çözülen hatalar

| Görülen hata | Sebep | Çözüm |
|--------------|-------|-------|
| `flutter run` listesinde iPhone yok: `No supported devices found with name or id matching 'iPhone 16 Pro'` | Simülatör kapalıydı ya da tam açılmadan komut çalıştı (bilgisayar uykudan/yeniden başlatmadan sonra) | `xcrun simctl boot "iPhone 16 Pro"` ve `xcrun simctl bootstatus "iPhone 16 Pro"` ile simülatörün açılması beklendi, sonra `flutter run` çalıştırıldı |
| `The Android emulator exited with code 1 during startup` | Diskte yeterli boş alan yoktu. Hata mesajı sebebi göstermiyordu | `~/Library/Android/sdk/emulator/emulator -avd Medium_Phone_API_37.0` ile asıl hata okundu, disk alanı açıldı. Yarım kalan oturum için `~/.android/avd/*.avd/*.lock` dosyaları silinebilir |
| Hot reload sonrası `Null check operator used on a null value` (`_WidgetsAppState._onGenerateRoute`) | `MaterialApp`'te `home:` yerine `routes:` kullanılmaya geçildi. Hot reload uygulamanın başlangıç rotasını yeniden kurmuyor | Uygulama `R` (hot restart) ile ya da baştan yeniden başlatıldı. Rota yapısı değişince hot reload yerine hot restart kullanılmalı |
| `flutter doctor` / `flutter devices` uyarısı: `Browsing on the local area network for ... iPhone ... (code -27)` | Aynı ağdaki iPhone'lar kablosuz geliştirme için aranıyor ama Geliştirici Modu kapalı | Zararsız uyarı. Simülatör kullanıldığı için yok sayıldı |
| `flutter pub get`: `5 packages have newer versions incompatible with dependency constraints` | Bazı paketlerin daha yeni ana sürümleri var | Bilgi mesajı, hata değil. Sürümler `pubspec.lock` ile sabit tutuldu |
| `git push` için tarayıcıda "Authorize your device" kodu istendi | `gh auth login` cihaz kodunu tarayıcıda değil terminalde gösteriyor | Kod terminaldeki `First copy your one-time code` satırından kopyalandı |

**Platform farkları için alınan önlemler (4. hafta):** Android emülatörü
bilgisayara `localhost` ile değil `10.0.2.2` ile ulaşır. Android ayrıca HTTP
(şifresiz) trafiğe varsayılan olarak izin vermez. Bunlar
`lib/services/api_ayarlari.dart` ve
`android/app/src/main/res/xml/network_security_config.xml` dosyalarında
ayarlandı.

## DartPad ilk program (1. hafta)

`dartpad/hafta1_merhaba_dunya.dart` dosyası [DartPad](https://dartpad.dev)'e
yapıştırılıp çalıştırılır. Dosyada `main()`, `void`, `print()`, tek ve çok
satırlı yorumlar, ders notundaki "Merhaba Dünya" örneği ve gardırop temalı
çok satırlı çıktı örneği bulunur. Beklenen çıktı dosyanın sonunda yazılıdır.

```bash
dart run dartpad/hafta1_merhaba_dunya.dart      # yerelde çalıştırma
dart run lib/hafta2_dart_temelleri.dart         # 2. hafta örnekleri
```

## Ekran görüntüleri

Android emülatörü ve iOS Simulator ekran görüntüleri
`docs/ekran_goruntuleri/` klasörüne eklenecektir.

## Backend'e bağlanma

### Gerçek Web API (önerilen)

Web projesi Mac'te SQLite ile çalışabilir (.NET 10 SDK gerekir):

```bash
cd ../DigitalGardrop_web/DigitalGardrop.Web
Database__Provider=Sqlite dotnet run --launch-profile http
```

Uygulama açılışta giriş ekranını gösterir. Web sitesindeki hesapla giriş
yapılır; hesap yoksa uygulamadan kayıt olunabilir. Giriş yapmadan
**örnek verilerle göz at** seçeneği de vardır.

Yönetim sekmesini denemek için geliştirme ortamında bir Admin hesabı
oluşturulabilir (yalnızca `Development` ortamında çalışır):

```bash
SeedAdmin__Email=admin@dijitalgardirop.com SeedAdmin__Password=Admin1234 \
Database__Provider=Sqlite dotnet run --launch-profile http
```

### Sahte API (.NET kurulu değilse)

`tool/mock_api_sunucu.dart`, gerçek backend'in JSON hesap API'sini ve
veri biçimini taklit eder. Hesaplar:

| Hesap | Parola | Rol |
|---|---|---|
| `demo@dijitalgardirop.com` | `Demo1234!` | Kullanıcı |
| `admin@dijitalgardirop.com` | `Admin1234` | Yönetici (Admin) |

```bash
dart run tool/mock_api_sunucu.dart       # modlar: normal, bos, bozuk, hata, yavas
```

Gerçek bir telefonda denemek için bilgisayarın yerel IP adresi verilir:

```bash
flutter run --dart-define=API_BASE_URL=http://192.168.1.20:5038
```

## Klasör yapısı

```
lib/
  main.dart                          Uygulama, rotalar ve Ana Sayfa
  models/hesap_bilgisi.dart          Oturumdaki hesap ve roller
  hafta2_dart_temelleri.dart         2. hafta Dart örnekleri
  data/ornek_kiyafetler.dart         Yerel örnek veriler
  models/clothing_item.dart          Kıyafet modeli (fromJson / toJson)
  models/category.dart               Kategori modeli
  models/json_yardimcilari.dart      Güvenli JSON alan okuma
  models/kiyafet_form_verisi.dart    Ekleme/düzenleme isteği gövdesi
  data/secenekler.dart               Kategori, mevsim ve stil seçenekleri
  logic/gardirop_islemleri.dart      Filtreleme, kontrol akışı, koleksiyonlar
  logic/form_dogrulama.dart          Giriş/kayıt form kuralları
  services/api_ayarlari.dart         Taban adres ve zaman aşımı
  services/api_client.dart           HTTP istemcisi ve oturum çerezi
  services/api_exception.dart        Hata türleri ve kullanıcı mesajları
  services/form_yardimcilari.dart    Set-Cookie ayrıştırma
  services/oturum_servisi.dart       JSON API ile giriş / kayıt / çıkış
  services/kiyafet_repository.dart   Veri kaynağı: Web API / yerel örnek
  services/yonetim_servisi.dart      Yönetici kategori işlemleri
  services/fotograf_secici.dart      Galeriden fotoğraf seçme (image_picker)
  widgets/kiyafet_karti.dart         Liste kartı ve kategori ikonu
  screens/gardirobum_sayfasi.dart    Liste, arama, filtre, yükleme/hata
  screens/kiyafet_detay_sayfasi.dart Kıyafet detayı
  screens/giris_sayfasi.dart         Giriş ekranı
  screens/kayit_sayfasi.dart         Kayıt ekranı
  screens/kiyafet_form_sayfasi.dart  Kıyafet ekleme / düzenleme formu
  screens/oturum_kapisi.dart         Oturuma göre giriş / uygulama yönlendirmesi
  screens/ana_kabuk.dart             Alt menü (NavigationBar) ve sekmeler
  screens/profil_sayfasi.dart        Profil, gardırop özeti, çıkış
  screens/yonetim_sayfasi.dart       Yönetim paneli ve kategori yönetimi
dartpad/
  hafta1_merhaba_dunya.dart          1. hafta DartPad ilk program
test/
  widget_test.dart                   Ekran, gezinme, giriş/kayıt testleri
  gardirop_islemleri_test.dart       Filtreleme ve koleksiyon testleri
  hafta2_dart_temelleri_test.dart    Tip dönüşümü, null safety, sınır durumları
  model_test.dart                    fromJson / toJson testleri
  api_client_test.dart               MockClient ile API, çerez, hata testleri
  oturum_servisi_test.dart           JSON giriş / kayıt / çıkış testleri
  form_yardimcilari_test.dart        Çerez ayrıştırma ve form doğrulama
  kiyafet_crud_test.dart             Ekleme / düzenleme / silme ve kategoriler
  hafta6_test.dart                   Hesap, roller, 401/403/409, yükleme
tool/
  mock_api_sunucu.dart               Sahte Web API
docs/
  api_sozlesmesi.md                  Mobil – Web API sözleşmesi
  ekran_goruntuleri/                 README ekran görüntüleri
```

## Haftalık ilerleme

### 1. Hafta (Lider: Taha Çetin)
- Flutter kurulumu, `flutter create` ile proje iskeleti ve Material 3
  Dijital Gardırop açılış ekranı
- *Sonradan tamamlananlar (30 Kasım):* Proje planla uyumlu olması için
  `mobile/` klasörüne taşındı. README'ye sürümler, kurulum adımları ve görülen
  hatalar eklendi. DartPad "Merhaba Dünya" örneği ve ekran görüntüleri eklendi.

### 2. Hafta (Lider: Taha Çetin)
- Dart veri tipleri, var/final/const, null safety (`?`, `??`), aritmetik,
  karşılaştırma ve mantıksal operatörler, string interpolation
- *Sonradan tamamlananlar (30 Kasım):* `num` tipi, `int.parse` /
  `double.parse` / `toString` dönüşümleri, `?.` ve `!` operatörleri, başarısız
  dönüşüm, null ve tip uyuşmazlığı sınır durumları ile bunların testleri
  (`test/hafta2_dart_temelleri_test.dart`)

### 3. Hafta (Lider: Hüseyin Can Özdüzen)
- **Ekranlar ve gezinme:** Ana Sayfa → Gardırobum → Kıyafet Detay
  (`Navigator.pushNamed`, `Navigator.push`, `Navigator.popUntil`)
- **Arama ve filtre:** Ad veya renge göre arama (Türkçe İ/ı uyumlu),
  kategori çipleri ve kategori başına kıyafet sayısı
- **Boş durumlar:** Sonuçsuz arama, boş kategori ve boş gardırop mesajları
- **Dart kontrol akışı** (`lib/logic/gardirop_islemleri.dart`):
  - `if / else if / else` → `bosSonucMesaji`
  - `switch` → `mevsimIpucu`, switch ifadesi → `kategoriIkonu`
  - `for-in` → `kiyafetleriFiltrele`, klasik `for` → `kategoridekiKiyafetSayisi`
  - `while` → `ayniRenktekiDigerKiyafet`
  - Arrow fonksiyonlar → `turkceKucukHarf`, `kategoriyeUyuyorMu`
- **Yerleşim:** `Padding`, `Column`, `Row`, `Expanded`; uzun adlar için
  `maxLines` / `TextOverflow.ellipsis`
- **Testler:** Gezinme, arama (sonuçlu/sonuçsuz), kategori filtresi,
  boş gardırop ve dar ekranda uzun ad testleri

### 4. Hafta (Lider: Hüseyin Can Özdüzen)
- **Model sınıfları:** `ClothingItem` ve `Category`; null safety kurallarına
  uygun `fromJson` / `toJson`. Eksik isteğe bağlı alanlar "Belirtilmemiş",
  zorunlu alanı (`id`, `name`) eksik kayıtlar reddedilir, listedeki bozuk
  kayıtlar atlanır.
- **Koleksiyonlar:** `farkliRenkler` (Set), `kategoriyeGoreGrupla` (Map),
  `filtreKategorileri` (Set + where), `kiyafetListesiniCoz` (whereType + map).
- **API katmanı:** `http` paketiyle `ApiClient` (adres, zaman aşımı, durum
  kodu, UTF-8 JSON çözme ayrı adımlar) ve `KiyafetRepository` arayüzü.
- **Giriş / kayıt ekranları:** Web projesindeki hesapla giriş ve yeni
  hesap oluşturma. 4. haftada backend'in `/Account/Login` ve
  `/Account/Register` formları kullanılıyordu; 6. haftada JSON hesap
  API'sine geçildi. Oturum çerezi
  (`DigitalGardrop.Identity`) saklanır ve API isteklerine eklenir. Form kuralları
  web ViewModel'leriyle aynıdır.
- **Durumlar:** Yükleniyor, giriş gerekli (401), bağlantı / zaman aşımı /
  sunucu / geçersiz veri hataları, **Giriş yap**, **Tekrar dene**,
  **Örnek verilerle devam et**, çıkış yap ve boş liste.
- **Gerçek backend uyumu:** `/api/categories` backend'de olmadığı için
  kaldırıldı, kategoriler kıyafet listesinden üretilir. Göreli görsel adresleri
  (`/uploads/...`) tam adrese çevrilir. Sözleşme backend koduna göre
  güncellendi (`docs/api_sozlesmesi.md`).
- **Platform ayarları:** Android emülatörü → `10.0.2.2:5038`, iOS →
  `localhost:5038`; Android `INTERNET` izni ve yerel HTTP izni; iOS
  `NSAllowsLocalNetworking`.
- **Testler:** Model, API (MockClient ile 200/302/401/404/500, zaman aşımı,
  bağlantı hatası, geçersiz JSON, çerez), giriş/kayıt akışı, form doğrulama
  ve ekran testleri.

### 5. Hafta (Lider: İhsan Emir Kantar, sorumlu üye: Hüseyin Can Özdüzen)
- **Tam CRUD (Web API üzerinden):** `GET /api/clothingitems` (liste),
  `GET /{id}` (detay), `POST` (ekleme), `PUT /{id}` (düzenleme),
  `DELETE /{id}` (silme). Yazma isteklerinde backend'in istediği antiforgery
  anahtarı `/api/clothingitems/antiforgery-token` adresinden alınır ve
  `RequestVerificationToken` başlığıyla gönderilir.
- **Ekleme/düzenleme formu** (`screens/kiyafet_form_sayfasi.dart`): `Form`,
  `FormState`, `TextFormField` ve `DropdownButtonFormField`. Kurallar web
  `ClothingItemApiRequest` ile aynı: ad 3–80 karakter, renk en fazla 30
  karakter, kategori, mevsim ve stil zorunlu.
- **Sunucu doğrulaması:** Backend 400 ve ModelState hataları döndürürse
  alan mesajları formda listelenir. 404 ve bağlantı yok durumları kullanıcıya
  açıklanır.
- **Güvenli (iyimser olmayan) güncelleme:** Liste ve detay yalnızca sunucu
  kaydı onayladıktan sonra yeniden yüklenir. Detay düzenlemeden sonra
  `GET /{id}` ile güncellenir. Listede aşağı çekerek yenileme var.
- **Yükleme ve geri bildirim:** Kaydet düğmesinde yükleniyor göstergesi,
  başarı/başarısızlık mesajları ve silme onay diyaloğu.
- **Kategoriler:** Form önce `/api/categories` adresini dener. Backend'de bu
  uç nokta henüz olmadığı için (404) veritabanı tohum verisindeki 5 kategori
  kullanılır. Uç nokta eklendiğinde mobilde değişiklik gerekmez.
- **Detay:** Detay ekranı açılırken güncel kayıt `GET /{id}` ile sunucudan
  alınır; kayıt silinmişse kullanıcıya bildirilir.
- **Fotoğraf:** Mevcut fotoğraflar liste kartlarında ve detayda gösterilir,
  düzenlemede korunur.
  Fotoğraf yükleme için backend'de API uç noktası olmadığından bu hafta
  eklenmedi; `image_picker` değerlendirmesi `docs/api_sozlesmesi.md`
  dosyasında.
- **Sahte API:** `tool/mock_api_sunucu.dart` artık ekleme, düzenleme, silme,
  antiforgery ve 400 doğrulama yanıtlarını da gerçek backend gibi taklit eder.
- **Testler:** CRUD istekleri, antiforgery başlığı ve yenileme, 400 alan
  hataları, göreli görsel adresi, kategori yedeği, bellekte CRUD, form
  kuralları ve ekleme / düzenleme / onaylı silme ekran testleri.

### 6. Hafta (Lider: İhsan Emir Kantar, sorumlu üye: Hüseyin Can Özdüzen)
- **Oturuma göre yönlendirme** (`screens/oturum_kapisi.dart`): Uygulama
  açılışta giriş ekranını gösterir. Giriş başarılı olunca alt menülü ana
  kabuğa geçilir; çıkışta açık tüm ekranlar kapanıp giriş ekranına dönülür.
  Giriş yapmadan örnek verilerle gezinme modu da vardır.
- **Alt menü (Material 3 `NavigationBar`)**: Ana Sayfa, Gardırop, Profil ve
  yalnızca yöneticiye görünen Yönetim sekmeleri. Uygulamada en az 6 ekran
  var: giriş, kayıt, ana sayfa, gardırop, detay, ekleme/düzenleme formu,
  profil, yönetim paneli, kategori yönetimi, içerik yönetimi.
- **Auth API entegrasyonu:** Giriş, kayıt ve çıkış HTML formları yerine
  JSON uç noktalarıyla yapılır: `POST /api/account/login`,
  `POST /api/account/register`, `POST /api/account/logout`
  (`services/oturum_servisi.dart`). Hatalı bilgi (401) ve 5 hatalı denemede
  kilitlenen hesap (423) sunucunun mesajıyla gösterilir; kayıt hataları
  (kayıtlı e-posta, parola kuralları) alan alan listelenir.
- **Sunucu taraflı çıkış:** Çıkışta sunucudaki oturum da kapatılır, eski
  çerez bir daha kullanılamaz. Sunucuya ulaşılamasa bile telefondaki oturum
  kapanır.
- **Hesap ve roller:** Giriş yanıtında ve `GET /api/account/me` ile ad,
  e-posta, roller ve `isAdmin` alınır (`models/hesap_bilgisi.dart`).
  Yönetim sekmesi bu bilgiye göre gösterilir; asıl yetki kontrolü
  sunucudadır.
- **Profil ekranı:** Hesap bilgileri, rol etiketi, kategori ve mevsime göre
  gardırop özeti, onaylı çıkış.
- **Yönetim paneli:** Kategori ekleme, yeniden adlandırma ve silme
  (`/api/categories`, yalnızca Admin). Kıyafeti olan kategori silinmek
  istenirse sunucunun 409 mesajı gösterilir. İçerik yönetimi ekranında
  yönetici tüm kullanıcıların kıyafetlerini görür.
- **401/403 ve oturum süresi:** Oturum açıkken sunucu 401 dönerse oturum
  kapatılır, açık ekranlar kapanır ve "Oturumunun süresi doldu" mesajıyla
  giriş ekranı açılır. 403'te "Bu işlem için yetkin yok" gösterilir.
- **Fotoğraf seçme ve yükleme:** Formda `image_picker` ile galeriden
  fotoğraf seçilir, önizlenir; kıyafet kaydedildikten sonra
  `POST /api/clothingitems/{id}/image` adresine `multipart/form-data` ile
  yüklenir. Tür (jpg, jpeg, png, webp) ve boyut (5 MB) web formuyla aynı
  kurallarla önceden denetlenir. iOS için `NSPhotoLibraryUsageDescription`
  izin metni eklendi.
- **Görsel adresinde sahiplik doğrulaması:** Backend, yerel fotoğraf
  adresinin (`/uploads/clothing/{kullanıcı}/...`) kıyafetin sahibine ait
  ve sunucuda gerçekten var olan bir dosya olduğunu kontrol eder; başka
  kullanıcının fotoğrafı bir kayda bağlanamaz.
- **Kategoriler:** Sunucu boş liste dönerse sabit kategorilere dönülmez;
  formda "Henüz kategori tanımlanmamış" uyarısı gösterilir. Sabit liste
  yalnızca kategori API'si olmayan eski backend'de (404) kullanılır.
- **HTTPS zorunluluğu:** Yayın (release) sürümünde API adresi `https://`
  değilse uygulama başlamaz (`ApiAyarlari.adresiDogrula`). Geliştirmede
  emülatör/simülatör yerel API'ye `http://` ile bağlanabilir. Backend'de
  Development dışında oturum çerezi yalnızca HTTPS ile gönderilir; HSTS ve
  HTTPS yönlendirmesi zaten açık.
- **Oturum bilgisinin saklanması:** Oturum çerezi yalnızca bellekte tutulur,
  uygulama kapanınca tekrar giriş istenir. Backend çerezi kalıcı olmadığı
  ve 60 dakikalık kayan süreye sahip olduğu için `flutter_secure_storage`
  ile saklamak bu aşamada eklenmedi (değerlendirme `docs/api_sozlesmesi.md`
  içinde).
- **Backend'e eklenen API'ler (web ekibinin onayıyla):** `AccountApiController`
  (`login`, `register`, `logout`, `me`), `CategoriesApiController`
  (`/api/categories`), kıyafet fotoğrafı yükleme uç noktası, görsel sahiplik
  kontrolü ve geliştirme ortamı için isteğe bağlı yönetici tohumu
  (`SeedAdmin`).
- **Sahte API:** JSON giriş/kayıt/çıkış, hesap kilitleme, Admin hesabı,
  roller, 403/409, kategori yönetimi, fotoğraf yükleme, görsel sahiplik
  kuralı ve `kategorisiz` modu eklendi.
- **Testler:** JSON giriş/kayıt/çıkış (401, 423, alan hataları, sunucu
  taraflı çıkış), HTTPS kuralı, boş kategori, hesap bilgisi, 401/403/409
  eşlemesi, oturum süresi bildirimi,
  multipart yükleme, yönetim servisi, form kuralları; giriş yönlendirmesi,
  alt menü, profil, çıkış, oturum süresi, yönetici sekmesi ve fotoğraf
  seçme ekran testleri.
