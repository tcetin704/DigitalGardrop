# DigitalGardrop · 8. hafta · iOS

## Mac’te çalıştırma

1. Flutter, Xcode, iPhone Simulator ve Python 3 bulunan Mac’te arşivi aç. Klasörün adı `~/iOS8/mobile` olursa Windows başlatıcısı da aynı dizini kullanır.
2. Güncel web sunucusunu ayrı çalıştır. Yerel test için varsayılan adres `http://localhost:5038`. Birden fazla cihazda aynı sunucuyu ve hesabı kullan. Gerçek iPhone için erişilebilir HTTPS adresi gerekir.
3. Terminalde aşağıdaki komutları çalıştır.

```bash
cd ~/iOS8/mobile
bash ./iOS-Baslat.command
```

Farklı sunucu için `DG_API_URL=https://sunucunuz.example bash ./iOS-Baslat.command` kullan. Windows üzerinden çalıştırırken uzak Mac’te aynı mobil kaynakları hazırla, `DG_MAC` değişkenine SSH hedefini ata ve `iOS-Baslat.bat` dosyasını aç. Bu betik kaynakları kopyalamaz. Windows tek başına iPhone Simulator çalıştıramaz.

## Gösterim sırası

- Gerçek bir API hesabıyla giriş yap. Örnek veri modunda Stüdyo görünmez.
- Gardıroba fotoğraflı bir üst ve alt giyim parçası ekle. Stüdyo → Stil asistanı bölümünde “Günlük bir kombin öner” yaz. Yanıttaki kaynak etiketini ve parçaları göster. Hava durumu için şehir içeren örneği kullan. Şehir bilgisi hava hizmetine iletilebilir. Harici yapay zekâ izni başlangıçta kapalıdır.
- En az iki parçalı bir öneriyi adlandırıp kaydet. “Sanal denemede aç” ile seçimi kontrol et. Sunucu uygun bulmazsa eksik fotoğraf veya parça sayısı açıklamasına bak. Ana sayfadaki Kombinlerim ve Stüdyo aynı sunucu kayıtlarına bağlanır.
- Stüdyo → Sanal deneme → Deneme profilim bölümünde kendi giyinik ön, yan ve arka fotoğraflarını ve dört ölçünü gir. Portre isteğe bağlıdır. Her fotoğraf en çok 5 MB olabilir. Profil saklama onayı ile deneme gönderim onayı ayrıdır. Profilin varsa yalnız ölçüleri güncelleyebilirsin.
- Tek seferlik fotoğraf veya kayıtlı profil seç. Tek kıyafet ya da 2–10 parçalı kombin kullanılabilir. Ücretli işlem için sunucu yapılandırması ve her denemede açık onay gerekir. Servis kapalıyken geçmiş okunur ve yeni istek engellenir. Sonuç bir görsel tahmindir.
- Hazır görseli Denemelerim listesinden aç. Sonuç ve profil ayrı ayrı silinebilir. Bağlantı kesilirse tekrar göndermeden önce geçmişi yenile.

## Doğrulama

```bash
flutter pub get
flutter analyze
flutter test
```

İsteğe bağlı gerçek API testi için yalnızca boş, geçici SQLite veritabanlı geliştirme sunucusunu `http://127.0.0.1:51987` adresinde, görsel sağlayıcısı kapalı olarak çalıştır. `flutter test tool/yerel_api_test.dart` geçici kullanıcı ve kıyafetler oluşturur. Üretim veritabanında çalıştırma. Testteki tek renkli JPEG yalnızca multipart yükleme kontrolünde kullanılır.

Bu paket mobil kaynakları içerir. Sunucuyu, veritabanını, kişisel fotoğrafları ve servis anahtarlarını içermez.

## Web ile ortak işlemler

- Stil asistanında ilk mesajdan önce **Sohbeti arşive kaydet** seçeneğini aç. Geçmiş simgesiyle web veya mobildeki aynı hesaba ait konuşmayı seç. Menüden adını değiştir, sil veya yeni bir sohbet başlat. Yeni ve tekrar açılan sohbetlerde dış AI izni kapalı başlar. Geçici konuşmalar arşivlenmez.
- **Sanal deneme → Deneme profilim → Yüz alanını seç** ile yeni ya da kayıtlı ön fotoğrafta bir dikdörtgen çiz. Alanı onayladıktan sonra profili kaydet. Fotoğrafı değiştirince eski alan geçersiz olur. Alanı kaldırmak için ilgili düğmeyi kullanıp tekrar kaydet.
- **Stüdyo → Sanal Podyumum** özel sonuç arşivini açar. Başarılı bir deneme varsa yapılandırılmış Meshy hesabıyla ayrıca ücretli üretim onayı verilebilir. Model tamamlandığında döndürme, yakınlaştırma, GLB indirme ve silme seçenekleri sunulur. Uygulamada Google model-viewer 4.4.0 ve lisansı assets/podyum altında bulunur.
- **Gardırop → Gelişmiş kıyafet ekle** veya Stüdyo kartları üzerinden tek ürün, üzerimdeki kıyafet, HTTPS resim bağlantısı ve 2–4 ürün ekleme formlarına ulaşılır. İnternet seçimi kaynağın CORS iznine bağlıdır. AI gerektiren işlemlerde sağlayıcı sunucuda yapılandırılmalıdır.
- **Sosyal akış → Gönderilerim** hesaba ait paylaşımları, **Yönetim → Akış moderasyonu** yetkili yönetici ekranını açar. Web API mevcut gönderi metnini düzenleme hizmeti sunmuyor.
- Podyum, gelişmiş yükleme, kişisel gönderiler ve moderasyon iOS içindeki geçici WebKit oturumunda sunulur. Diğer ana işlemler Flutter üzerinden yapılır. Web sunucusunun MVC sayfaları ile statik CSS ve JS dosyaları aynı adreste erişilebilir olmalıdır. iOS üzerinde uygulama tamamen kapatılıp tekrar derlenmelidir. Sadece hot reload Swift değişikliklerini yüklemez.

## Doğrulama sınırları

Windows üzerinde Flutter ve izole yerel ASP.NET sunucusu ile test yapıldı. Mobil genişlikte WebKit ve Swift sözdizimi kontrolü Xcode derlemesinin yerini tutmaz. Mac’te flutter build ios --simulator ile derlemeyi ve gerçek iOS oturum geçişini kontrol et. Ücretli OpenAI ve Meshy çağrıları kapalı tutuldu. Başarılı gerçek model üretimi, görüntüsü ve GLB paylaşımı cihazda ayrıca sınanmalıdır.
