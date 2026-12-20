# Hafta 8 — Görsel stüdyosu ve 3D podyum

## Kıyafet ekleme
- Sadece kıyafet: JPG/PNG/WebP, yerel 1024×1024 standart; isteğe bağlı OpenAI katalog düzenleme.
- Üzerimdeki kıyafet: hedef ürünün tarifi ve açık AI onayı ile tek ürün ayrıştırma.
- İnternetten: HTTPS doğrudan resim bağlantısı tarayıcı tarafından okunur (CORS gerekir). Bağlantı engellenirse dosyayı indirip yükle. Sunucu kullanıcı URL'sine istek göndermez.
- Birden fazla kıyafet: 2–4 ürün için ayrı ad, konum/tarif, kategori, renk, mevsim, stil. Her biri OpenAI ile ayrı işlenir; tüm ürünler başarılıysa tek veritabanı kaydı işlemiyle eklenir. AI ücretlidir ve görüntüyü tahmini yeniden oluşturabilir.

## Sanal deneme
Yeni üretimlerde yüksek kaliteli moda stüdyosu kompozisyonu, sıcak fildişi/taş tonları, doğal gölge ve tam boy kadraj. Önceki görseller otomatik değişmez. Kalite `TryOn:Quality` üzerinden değiştirilebilir; varsayılan medium.

## 3D üretim
Meshy API v2 kullanılır. OpenAI anahtarı bu servis için geçerli değildir. Meshy anahtarı ASP.NET User Secrets veya `MESHY_API_KEY` üzerinden tanımlanır.
Kurulum:
```sh
cd DigitalGardrop_web/DigitalGardrop.Web
read -rs 'MESHY_KEY?Meshy API anahtarını yapıştır: '
echo
dotnet user-secrets set "TryOn3D:ApiKey" "$MESHY_KEY"
unset MESHY_KEY
dotnet run --launch-profile http -- --Database:Provider Sqlite
```

Yerel görüntüleyici: wwwroot/lib/model-viewer/model-viewer.min.js (Google model-viewer 4.4.0). Ekip üyeleri dosya repoya eklenmemişse resmi Google CDN'den aynı sürümü indirebilir. GLB indirme görüntüleyici olmasa da çalışır.

Sanal Podyumum > başarılı 2D deneme > 3D model oluştur. Açık onay sonrası AI tarafından üretilmiş deneme görseli Meshy'ye gönderilir; referans vücut fotoğrafları veya ölçüler gönderilmez. API kredisi harcanabilir. Oluşturulan model kendi hesabından görülebilir ve silinebilir. 3D model tek görüntüden tahmini dokulu bir mesh'tir, vücut taraması, fizik simülasyonu veya beden doğruluğu garantisi değildir. Uygulama sonuçları App_Data/TryOnModels altında tutar; bu klasör Git'e yüklenmemelidir. Harici sağlayıcının veri saklama koşulları ayrıca geçerlidir. Belirsiz isteklerde yinelenen ücretli çağrılar otomatik yapılmaz; Meshy hesap panelini kontrol et.

Kaynaklar:
- https://docs.meshy.ai/en/api/v2/image-to-3d
- https://docs.meshy.ai/en/api/v2/tasks
- https://modelviewer.dev/
