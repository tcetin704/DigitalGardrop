import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/main.dart';
import 'package:digital_gardrop_mobile/models/clothing_item.dart';
import 'package:digital_gardrop_mobile/screens/gardirobum_sayfasi.dart';
import 'package:digital_gardrop_mobile/screens/giris_sayfasi.dart';
import 'package:digital_gardrop_mobile/screens/kayit_sayfasi.dart';
import 'package:digital_gardrop_mobile/screens/kiyafet_form_sayfasi.dart';
import 'package:digital_gardrop_mobile/models/kiyafet_form_verisi.dart';
import 'package:digital_gardrop_mobile/screens/kiyafet_detay_sayfasi.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/kiyafet_repository.dart';
import 'package:digital_gardrop_mobile/services/oturum_servisi.dart';
import 'package:digital_gardrop_mobile/services/yonetim_servisi.dart';
import 'package:digital_gardrop_mobile/services/fotograf_secici.dart';
import 'package:digital_gardrop_mobile/models/category.dart';
import 'package:digital_gardrop_mobile/models/hesap_bilgisi.dart';

import 'dart:typed_data';

import 'package:digital_gardrop_mobile/widgets/kiyafet_karti.dart';

void main() {
  testWidgets('Dijital Gardrop ana sayfa testi', (WidgetTester tester) async {
    // Uygulamayi baslat.
    await tester.pumpWidget(const DigitalGardropApp());

    // 6. HAFTA: Oturum yokken acilis ekrani giris ekranidir.
    expect(find.byKey(const Key('kokGirisEkrani')), findsOneWidget);

    // Giris yapmadan ornek verilerle ana sayfaya gec.
    final ornekVeri = find.byKey(const Key('ornekVeriModuButonu'));
    await tester.ensureVisible(ornekVeri);
    await tester.tap(ornekVeri);
    await tester.pumpAndSettle();

    // Ana sayfa basligini kontrol et.
    expect(find.text('Gardırobuna Hoş Geldin!'), findsOneWidget);

    // Kategori basligini kontrol et.
    expect(find.text('Kıyafet Kategorileri'), findsOneWidget);

    // Ornek kiyafet kontrolu.
    expect(find.text('Siyah Basic Tişört'), findsOneWidget);

    // Ana sayfanin temel yapisini kontrol et (alt menulu kabuk icinde).
    expect(find.byType(Scaffold), findsWidgets);
    expect(find.byKey(const Key('altMenu')), findsOneWidget);
  });

  // 3. HAFTA TESTLERI

  testWidgets('Ana Sayfa -> Gardırobum -> Detay -> geri dönüş', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      DigitalGardropApp(
        repository: OrnekVeriRepository(),
        oturum: _SahteOturum(girisYapilmis: true),
      ),
    );
    await tester.pumpAndSettle();

    // Ana sayfadan Gardirobum sekmesine gec.
    final buton = find.byKey(const Key('gardirobumButonu'));
    await tester.ensureVisible(buton);
    await tester.tap(buton);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aramaAlani')), findsOneWidget);

    // Bir kiyafete dokunup detay ekranina gec.
    await tester.tap(find.text('Mavi Kot Pantolon'));
    await tester.pumpAndSettle();
    expect(find.text('Kıyafet Detayı'), findsOneWidget);
    expect(find.text('Mavi Kot Pantolon'), findsOneWidget);
    expect(find.text('Dört Mevsim'), findsOneWidget);

    // Geri tusuyla Gardirobum ekranina don.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('aramaAlani')), findsOneWidget);

    // 6. HAFTA: Alt menuden ana sayfaya don.
    await tester.tap(find.byIcon(Icons.home_outlined));
    await tester.pumpAndSettle();
    expect(find.text('Gardırobuna Hoş Geldin!'), findsOneWidget);
  });

  testWidgets('Arama sonuçlu ve sonuçsuz durumda doğru çalışır', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: GardirobumSayfasi(repository: OrnekVeriRepository())),
    );
    await tester.pumpAndSettle();

    // Buyuk harf ve Turkce karakterle arama: SİYAH -> 2 sonuc.
    await tester.enterText(find.byKey(const Key('aramaAlani')), 'SİYAH');
    await tester.pump();
    expect(find.byType(KiyafetKarti), findsNWidgets(2));
    expect(find.text('Siyah Deri Ceket'), findsOneWidget);

    // Eslesmeyen arama: bos sonuc mesaji.
    await tester.enterText(find.byKey(const Key('aramaAlani')), 'zzz');
    await tester.pump();
    expect(find.byType(KiyafetKarti), findsNothing);
    expect(find.text('"zzz" ile eşleşen kıyafet bulunamadı.'), findsOneWidget);
  });

  testWidgets('Kategori filtresi yalnızca o kategoriyi gösterir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: GardirobumSayfasi(repository: OrnekVeriRepository())),
    );
    await tester.pumpAndSettle();

    final ayakkabiCipi = find.text('Ayakkabı (2)');
    await tester.ensureVisible(ayakkabiCipi);
    await tester.tap(ayakkabiCipi);
    await tester.pump();

    expect(find.byType(KiyafetKarti), findsNWidgets(2));
    expect(find.text('Beyaz Spor Ayakkabı'), findsOneWidget);
    expect(find.text('Kahverengi Deri Bot'), findsOneWidget);
  });

  testWidgets('Boş gardırop mesajı gösterilir', (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: GardirobumSayfasi(
          repository: OrnekVeriRepository(kiyafetler: const []),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(KiyafetKarti), findsNothing);
    expect(
      find.text('Gardırobun boş. İlk kıyafetini eklediğinde burada görünecek.'),
      findsOneWidget,
    );
  });

  testWidgets('Uzun kıyafet adı dar ekranda taşma hatası vermez', (
    WidgetTester tester,
  ) async {
    // 320 x 640 boyutunda dar bir telefon ekrani.
    tester.view.physicalSize = const Size(960, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);

    const uzunKiyafet = ClothingItem(
      id: 99,
      name: 'Çok Uzun İsimli Oversize Yünlü Balıkçı Yaka Kazak Kış Koleksiyonu',
      category: 'Üst Giyim',
      color: 'Açık Gri Melanj Tonlarında',
      season: 'Dört Mevsim',
      style: 'Günlük',
    );

    await tester.pumpWidget(
      const MaterialApp(
        home: KiyafetDetaySayfasi(kiyafet: uzunKiyafet, tumKiyafetler: []),
      ),
    );

    expect(tester.takeException(), isNull);
    expect(find.textContaining('Çok Uzun İsimli'), findsOneWidget);
  });

  // 4. HAFTA TESTLERI: yukleniyor / hata / tekrar dene

  testWidgets('Yükleniyor -> hata -> tekrar dene -> liste', (
    WidgetTester tester,
  ) async {
    final ilkIstek = Completer<List<ClothingItem>>();
    final repo = _SahteRepository([
      () => ilkIstek.future,
      () async => const [
        ClothingItem(
          id: 1,
          name: 'API Tişörtü',
          category: 'Üst Giyim',
          color: 'Yeşil',
          season: 'Yaz',
          style: 'Spor',
        ),
      ],
    ]);

    await tester.pumpWidget(
      MaterialApp(home: GardirobumSayfasi(repository: repo)),
    );

    // 1) Istek surerken yukleniyor gorunumu.
    expect(find.text('Kıyafetler yükleniyor...'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    // 2) Sunucu kapali: hata gorunumu.
    ilkIstek.completeError(const ApiException(ApiHataTuru.baglanti));
    await tester.pump();
    expect(find.text('Kıyafetler yüklenemedi'), findsOneWidget);
    expect(
      find.text(const ApiException(ApiHataTuru.baglanti).kullaniciMesaji),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.wifi_off), findsOneWidget);

    // 3) Tekrar dene: ikinci istek basarili.
    await tester.tap(find.byKey(const Key('tekrarDeneButonu')));
    await tester.pumpAndSettle();
    expect(repo.cagriSayisi, 2);
    expect(find.text('API Tişörtü'), findsOneWidget);
    expect(find.text('Sahte API'), findsOneWidget);
  });

  testWidgets('Hata ekranından örnek verilerle devam edilebilir', (
    WidgetTester tester,
  ) async {
    final repo = _SahteRepository([
      () async => throw const ApiException(ApiHataTuru.sunucu, durumKodu: 500),
    ]);

    await tester.pumpWidget(
      MaterialApp(home: GardirobumSayfasi(repository: repo)),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('kod: 500'), findsOneWidget);
    expect(find.byIcon(Icons.error_outline), findsOneWidget);

    await tester.tap(find.byKey(const Key('ornekVeriButonu')));
    await tester.pumpAndSettle();

    expect(find.byType(KiyafetKarti), findsWidgets);
    expect(find.text('Yerel örnek veri'), findsOneWidget);
  });

  testWidgets('Beklenmeyen hata da hata ekranında gösterilir', (
    WidgetTester tester,
  ) async {
    final repo = _SahteRepository([
      () async => throw StateError('beklenmeyen'),
    ]);

    await tester.pumpWidget(
      MaterialApp(home: GardirobumSayfasi(repository: repo)),
    );
    await tester.pumpAndSettle();

    expect(
      find.text(const ApiException(ApiHataTuru.bilinmeyen).kullaniciMesaji),
      findsOneWidget,
    );
  });

  // 4. HAFTA EKLERI: giris / kayit ekranlari

  testWidgets('Oturum yoksa açılışta giriş ekranı, giriş sonrası alt menü', (
    WidgetTester tester,
  ) async {
    final oturum = _SahteOturum();
    await tester.pumpWidget(
      DigitalGardropApp(repository: OrnekVeriRepository(), oturum: oturum),
    );
    await tester.pumpAndSettle();

    expect(find.text('Dijital Gardırop hesabına giriş yap'), findsOneWidget);
    expect(find.byKey(const Key('altMenu')), findsNothing);

    await tester.enterText(
      find.byKey(const Key('girisEposta')),
      'demo@ornek.com',
    );
    await tester.enterText(find.byKey(const Key('girisSifre')), 'Demo1234!');
    await _dokun(tester, const Key('girisButonu'));

    expect(find.byKey(const Key('altMenu')), findsOneWidget);
    expect(find.text('Gardırobuna Hoş Geldin!'), findsOneWidget);
    // Giris yapilmisken ana sayfada giris dugmesi gorunmez.
    expect(find.byKey(const Key('girisSayfasiButonu')), findsNothing);
    // Normal kullanicida Yonetim sekmesi yoktur.
    expect(find.text('Yönetim'), findsNothing);
  });

  testWidgets('Giriş formu boş gönderilince doğrulama mesajları çıkar', (
    WidgetTester tester,
  ) async {
    final oturum = _SahteOturum();
    await tester.pumpWidget(MaterialApp(home: GirisSayfasi(oturum: oturum)));

    await tester.tap(find.byKey(const Key('girisButonu')));
    await tester.pump();

    expect(find.text('E-posta zorunludur.'), findsOneWidget);
    expect(find.text('Şifre zorunludur.'), findsOneWidget);
    expect(oturum.girisCagrisi, 0);

    await tester.enterText(find.byKey(const Key('girisEposta')), 'can');
    await tester.tap(find.byKey(const Key('girisButonu')));
    await tester.pump();
    expect(find.text('Geçerli bir e-posta giriniz.'), findsOneWidget);
  });

  testWidgets('Hatalı şifrede sunucu mesajı gösterilir', (
    WidgetTester tester,
  ) async {
    final oturum = _SahteOturum(
      girisHatasi: const ApiException(ApiHataTuru.girisBasarisiz),
    );
    await tester.pumpWidget(MaterialApp(home: GirisSayfasi(oturum: oturum)));

    await tester.enterText(
      find.byKey(const Key('girisEposta')),
      'demo@ornek.com',
    );
    await tester.enterText(find.byKey(const Key('girisSifre')), 'yanlis');
    await tester.tap(find.byKey(const Key('girisButonu')));
    await tester.pumpAndSettle();

    expect(oturum.girisCagrisi, 1);
    expect(find.byKey(const Key('formHatasi')), findsOneWidget);
    expect(find.text('E-posta veya şifre hatalı.'), findsOneWidget);
  });

  testWidgets('401 -> Giriş yap -> giriş -> liste yüklenir -> çıkış', (
    WidgetTester tester,
  ) async {
    final oturum = _SahteOturum();
    final repo = _SahteRepository([
      () async => throw const ApiException(ApiHataTuru.yetkisiz),
      () async => const [
        ClothingItem(
          id: 7,
          name: 'Gerçek API Ceketi',
          category: 'Dış Giyim',
          color: 'Siyah',
          season: 'Kış',
          style: 'Klasik',
        ),
      ],
      () async => throw const ApiException(ApiHataTuru.yetkisiz),
    ]);

    await tester.pumpWidget(
      MaterialApp(
        home: GardirobumSayfasi(repository: repo, oturum: oturum),
      ),
    );
    await tester.pumpAndSettle();

    // 1) Oturum yok: kilit ikonu ve Giris yap dugmesi.
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(find.byKey(const Key('cikisButonu')), findsNothing);
    await tester.tap(find.byKey(const Key('girisYapButonu')));
    await tester.pumpAndSettle();

    // 2) Giris formu doldurulur.
    await tester.enterText(
      find.byKey(const Key('girisEposta')),
      'demo@ornek.com',
    );
    await tester.enterText(find.byKey(const Key('girisSifre')), 'Demo1234!');
    await tester.tap(find.byKey(const Key('girisButonu')));
    await tester.pumpAndSettle();

    // 3) Gardirobum'a donulur ve liste yeniden yuklenir.
    expect(oturum.girisCagrisi, 1);
    expect(repo.cagriSayisi, 2);
    expect(find.text('Gerçek API Ceketi'), findsOneWidget);
    expect(find.byKey(const Key('cikisButonu')), findsOneWidget);

    // 4) Cikis yapilinca tekrar giris istenir.
    await tester.tap(find.byKey(const Key('cikisButonu')));
    await tester.pumpAndSettle();
    expect(oturum.girisYapildi, isFalse);
    expect(find.byKey(const Key('girisYapButonu')), findsOneWidget);
  });

  testWidgets('Kayıt formu şifre eşleşmesini kontrol eder', (
    WidgetTester tester,
  ) async {
    final oturum = _SahteOturum();
    await tester.pumpWidget(MaterialApp(home: KayitSayfasi(oturum: oturum)));

    await tester.enterText(find.byKey(const Key('kayitAd')), 'Can');
    await tester.enterText(
      find.byKey(const Key('kayitEposta')),
      'can@ornek.com',
    );
    await tester.enterText(find.byKey(const Key('kayitSifre')), '1234567');
    await tester.enterText(
      find.byKey(const Key('kayitSifreTekrar')),
      '12345678',
    );
    await tester.tap(find.byKey(const Key('kayitButonu')));
    await tester.pump();

    expect(find.text('Şifre en az 8 karakter olmalıdır.'), findsOneWidget);
    expect(find.text('Şifreler eşleşmiyor.'), findsOneWidget);
    expect(oturum.kayitCagrisi, 0);
  });

  testWidgets('Başarılı kayıttan sonra giriş ekranında e-posta doldurulur', (
    WidgetTester tester,
  ) async {
    final oturum = _SahteOturum();
    await tester.pumpWidget(MaterialApp(home: GirisSayfasi(oturum: oturum)));

    await tester.tap(find.byKey(const Key('kayitOlBaglantisi')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('kayitAd')), 'Can');
    await tester.enterText(
      find.byKey(const Key('kayitEposta')),
      'can@ornek.com',
    );
    await tester.enterText(find.byKey(const Key('kayitSifre')), 'Sifre1234');
    await tester.enterText(
      find.byKey(const Key('kayitSifreTekrar')),
      'Sifre1234',
    );
    await tester.tap(find.byKey(const Key('kayitButonu')));
    await tester.pumpAndSettle();

    expect(oturum.kayitCagrisi, 1);
    expect(
      find.text('Kayıt başarılı. Şimdi giriş yapabilirsin.'),
      findsOneWidget,
    );
    expect(find.text('can@ornek.com'), findsOneWidget);
  });

  // 5. HAFTA TESTLERI: ekleme / duzenleme / silme

  testWidgets('Kıyafet ekleme: boş form doğrulanır, kayıt listeye eklenir', (
    WidgetTester tester,
  ) async {
    final repo = OrnekVeriRepository(kiyafetler: const []);
    await tester.pumpWidget(
      MaterialApp(home: GardirobumSayfasi(repository: repo)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('ekleButonu')));
    await tester.pumpAndSettle();
    expect(find.text('Kıyafet Ekle'), findsWidgets);

    // 1) Bos form: tum alan hatalari gorunur, kayit yapilmaz.
    await _dokun(tester, const Key('formKaydet'));
    expect(find.text('Kıyafet adı zorunludur.'), findsOneWidget);
    expect(find.text('Kategori seçiniz.'), findsOneWidget);
    expect(find.text('Renk zorunludur.'), findsOneWidget);
    expect(find.text('Mevsim zorunludur.'), findsOneWidget);
    expect(find.text('Stil zorunludur.'), findsOneWidget);
    expect(await repo.kiyafetleriGetir(), isEmpty);

    // 2) Form doldurulur ve kaydedilir.
    await tester.enterText(find.byKey(const Key('formAd')), 'Yeşil Kazak');
    await tester.pumpAndSettle();
    expect(find.text('Kıyafet adı zorunludur.'), findsNothing);
    expect(find.text('Kategori seçiniz.'), findsOneWidget);
    await _sec(tester, const Key('formKategori'), 'Üst Giyim');
    await tester.enterText(find.byKey(const Key('formRenk')), 'Yeşil');
    await _sec(tester, const Key('formMevsim'), 'Kış');
    await _sec(tester, const Key('formStil'), 'Günlük');
    await _dokun(tester, const Key('formKaydet'));

    // 3) Listeye donulur, kayit sunucudan (burada bellekten) yeniden alinir.
    expect(find.byKey(const Key('aramaAlani')), findsOneWidget);
    expect(find.text('Yeşil Kazak'), findsOneWidget);
    expect(find.text('Kıyafet eklendi.'), findsOneWidget);
    expect((await repo.kiyafetleriGetir()).single.category, 'Üst Giyim');
  });

  testWidgets('Detayda düzenleme ve onaylı silme', (WidgetTester tester) async {
    final repo = OrnekVeriRepository(
      kiyafetler: const [
        ClothingItem(
          id: 1,
          name: 'Mavi Kot',
          category: 'Alt Giyim',
          categoryId: 2,
          color: 'Mavi',
          season: 'Yaz',
          style: 'Günlük',
        ),
      ],
    );
    await tester.pumpWidget(
      MaterialApp(home: GardirobumSayfasi(repository: repo)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Mavi Kot'));
    await tester.pumpAndSettle();

    // Duzenleme: form mevcut degerlerle dolu gelir.
    await tester.tap(find.byKey(const Key('duzenleButonu')));
    await tester.pumpAndSettle();
    expect(find.text('Kıyafeti Düzenle'), findsOneWidget);
    expect(find.text('Mavi Kot'), findsOneWidget);
    expect(find.text('Alt Giyim'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('formAd')), 'Açık Mavi Kot');
    await _dokun(tester, const Key('formKaydet'));

    // Detay sunucudan yeniden alinan guncel kaydi gosterir.
    expect(find.text('Kıyafet Detayı'), findsOneWidget);
    expect(find.text('Açık Mavi Kot'), findsOneWidget);
    expect(find.text('Kıyafet güncellendi.'), findsOneWidget);

    // Silme: once vazgec, kayit durur.
    await tester.tap(find.byKey(const Key('silButonu')));
    await tester.pumpAndSettle();
    expect(find.text('Kıyafeti sil'), findsOneWidget);
    await tester.tap(find.byKey(const Key('silmeIptal')));
    await tester.pumpAndSettle();
    expect(await repo.kiyafetleriGetir(), hasLength(1));

    // Sonra onayla: listeye donulur ve liste bos gorunur.
    await tester.tap(find.byKey(const Key('silButonu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('silmeOnay')));
    await tester.pumpAndSettle();

    expect(await repo.kiyafetleriGetir(), isEmpty);
    expect(find.text('Kıyafet silindi.'), findsOneWidget);
    expect(
      find.text('Gardırobun boş. İlk kıyafetini eklediğinde burada görünecek.'),
      findsOneWidget,
    );
  });

  testWidgets('Sunucu 400 dönerse formda açıklama gösterilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(home: KiyafetFormSayfasi(repository: _ReddedenRepository())),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('formAd')), 'Yeşil Kazak');
    await _sec(tester, const Key('formKategori'), 'Aksesuar');
    await tester.enterText(find.byKey(const Key('formRenk')), 'Yeşil');
    await _sec(tester, const Key('formMevsim'), 'Yaz');
    await _sec(tester, const Key('formStil'), 'Spor');
    await _dokun(tester, const Key('formKaydet'));

    expect(find.byKey(const Key('formKayitHatasi')), findsOneWidget);
    expect(find.text('Kayıt yapılamadı'), findsOneWidget);
    expect(find.text('• Geçerli bir kategori seçiniz.'), findsOneWidget);
    // Form acik kalir, kullanici duzeltebilir.
    expect(find.text('Kıyafet Ekle'), findsOneWidget);
  });

  testWidgets('Detay açılınca güncel kayıt API\'den alınır', (
    WidgetTester tester,
  ) async {
    final repo = _GuncelDetayRepository();
    await tester.pumpWidget(
      MaterialApp(home: GardirobumSayfasi(repository: repo)),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Listedeki Ad'));
    await tester.pumpAndSettle();

    expect(repo.detayCagrisi, 1);
    expect(find.text('Sunucudaki Güncel Ad'), findsOneWidget);
    expect(find.text('Lacivert'), findsOneWidget);
  });

  testWidgets('Fotoğraflı kıyafetin kartında küçük resim gösterilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              KiyafetKarti(
                kiyafet: const ClothingItem(
                  id: 1,
                  name: 'Fotoğraflı Ceket',
                  category: 'Dış Giyim',
                  color: 'Siyah',
                  season: 'Kış',
                  style: 'Klasik',
                  imageUrl: 'http://localhost:5038/uploads/clothing/1/c.jpg',
                ),
                onTap: () {},
              ),
              KiyafetKarti(
                kiyafet: const ClothingItem(
                  id: 2,
                  name: 'Fotoğrafsız Ceket',
                  category: 'Dış Giyim',
                  color: 'Siyah',
                  season: 'Kış',
                  style: 'Klasik',
                ),
                onTap: () {},
              ),
            ],
          ),
        ),
      ),
    );

    expect(find.byKey(const Key('kartGorseli')), findsOneWidget);
    expect(find.byType(CircleAvatar), findsWidgets);
  });

  // 6. HAFTA TESTLERI: alt menu, profil, cikis, oturum suresi, yonetim, fotograf

  testWidgets('Profil hesap bilgisini ve gardırop özetini gösterir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      DigitalGardropApp(
        repository: OrnekVeriRepository(),
        oturum: _SahteOturum(girisYapilmis: true),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();

    expect(find.text('Can Özdüzen'), findsOneWidget);
    expect(find.text('can@ornek.com'), findsOneWidget);
    expect(find.text('Kullanıcı'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('ozetToplam')),
        matching: find.text('10'),
      ),
      findsOneWidget,
    );
    expect(find.text('Kategorilere göre'), findsOneWidget);
  });

  testWidgets('Profilden çıkış yapınca giriş ekranına dönülür', (
    WidgetTester tester,
  ) async {
    final oturum = _SahteOturum(girisYapilmis: true);
    await tester.pumpWidget(
      DigitalGardropApp(repository: OrnekVeriRepository(), oturum: oturum),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.person_outline));
    await tester.pumpAndSettle();
    // Kısa ekranlarda son düğme kaydırılana kadar oluşturulmayabilir.
    await tester.scrollUntilVisible(
      find.byKey(const Key('cikisYapButonu')),
      180,
      scrollable: find
          .descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await _dokun(tester, const Key('cikisYapButonu'));
    await tester.tap(find.byKey(const Key('cikisOnay')));
    await tester.pumpAndSettle();

    expect(oturum.girisYapildi, isFalse);
    expect(find.byKey(const Key('kokGirisEkrani')), findsOneWidget);
    expect(find.text('Çıkış yapıldı.'), findsOneWidget);
    expect(find.byKey(const Key('altMenu')), findsNothing);
  });

  testWidgets('Oturum süresi dolunca açık ekranlar kapanır, giriş istenir', (
    WidgetTester tester,
  ) async {
    final oturum = _SahteOturum(girisYapilmis: true);
    await tester.pumpWidget(
      DigitalGardropApp(repository: OrnekVeriRepository(), oturum: oturum),
    );
    await tester.pumpAndSettle();

    // Gardirop sekmesinde bir detay ekrani acik.
    await tester.tap(find.byIcon(Icons.checkroom_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mavi Kot Pantolon'));
    await tester.pumpAndSettle();
    expect(find.text('Kıyafet Detayı'), findsOneWidget);

    // Sunucu 401 dondu (ApiClient bildirimi).
    oturum.sureDolduBildirimi!();
    await tester.pumpAndSettle();

    expect(find.text('Kıyafet Detayı'), findsNothing);
    expect(find.byKey(const Key('kokGirisEkrani')), findsOneWidget);
    expect(find.textContaining('Oturumunun süresi doldu'), findsOneWidget);
  });

  testWidgets('Yönetici sekmesi yalnızca Admin hesabında görünür', (
    WidgetTester tester,
  ) async {
    final yonetim = _SahteYonetim();
    await tester.pumpWidget(
      DigitalGardropApp(
        repository: OrnekVeriRepository(),
        oturum: _SahteOturum(girisYapilmis: true, yonetici: true),
        yonetim: yonetim,
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Yönetim'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.admin_panel_settings_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('kategoriYonetimiKarti')));
    await tester.pumpAndSettle();

    // Liste ve kiyafet sayilari.
    expect(find.text('Kategori Yönetimi'), findsOneWidget);
    expect(find.text('Üst Giyim'), findsOneWidget);
    expect(find.text('3 kıyafet'), findsOneWidget);

    // Ekleme: once dogrulama, sonra kayit.
    await tester.tap(find.byKey(const Key('kategoriEkleButonu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('kategoriAdiKaydet')));
    await tester.pump();
    expect(find.text('Kategori adı zorunludur.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('kategoriAdiAlani')), 'Çanta');
    await tester.tap(find.byKey(const Key('kategoriAdiKaydet')));
    await tester.pumpAndSettle();
    expect(find.text('Kategori eklendi.'), findsOneWidget);
    expect(find.text('Çanta'), findsOneWidget);

    // Kiyafeti olan kategori silinemez: sunucunun 409 mesaji gosterilir.
    await tester.tap(find.byKey(const Key('kategoriSil1')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('kategoriSilOnay')));
    await tester.pumpAndSettle();
    expect(
      find.text('Bu kategoride kıyafet bulunduğu için silinemez.'),
      findsOneWidget,
    );
    expect(find.text('Üst Giyim'), findsOneWidget);
  });

  testWidgets('Formda fotoğraf seçilir ve kayıttan sonra yüklenir', (
    WidgetTester tester,
  ) async {
    final repo = _FotografliRepository();
    await tester.pumpWidget(
      MaterialApp(
        home: KiyafetFormSayfasi(
          repository: repo,
          fotografSecici: () async => SecilenFotograf(
            baytlar: Uint8List.fromList([1, 2, 3]),
            ad: 'kazak.jpg',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _dokun(tester, const Key('formFotografSec'));
    expect(find.byKey(const Key('formFotografOnizleme')), findsOneWidget);
    expect(find.textContaining('kazak.jpg'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('formAd')), 'Yeşil Kazak');
    await _sec(tester, const Key('formKategori'), 'Üst Giyim');
    await tester.enterText(find.byKey(const Key('formRenk')), 'Yeşil');
    await _sec(tester, const Key('formMevsim'), 'Kış');
    await _sec(tester, const Key('formStil'), 'Günlük');
    await _dokun(tester, const Key('formKaydet'));

    expect(repo.yuklenenler, ['kazak.jpg']);
    expect((await repo.kiyafetleriGetir()).single.name, 'Yeşil Kazak');
  });

  testWidgets('Sunucuda kategori yoksa form uyarı gösterir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KiyafetFormSayfasi(repository: _KategorisizRepository()),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('formKategoriYok')), findsOneWidget);
    expect(find.textContaining('Henüz kategori tanımlanmamış'), findsOneWidget);
    expect(find.byKey(const Key('formKaydet')), findsNothing);
  });

  testWidgets('Desteklenmeyen fotoğraf türü reddedilir', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: KiyafetFormSayfasi(
          repository: _FotografliRepository(),
          fotografSecici: () async => SecilenFotograf(
            baytlar: Uint8List.fromList([1, 2, 3]),
            ad: 'animasyon.gif',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await _dokun(tester, const Key('formFotografSec'));
    expect(find.byKey(const Key('formFotografHatasi')), findsOneWidget);
    expect(find.byKey(const Key('formFotografOnizleme')), findsNothing);
  });
}

/// Görünür hâle getirip dokunur ve animasyonların bitmesini bekler.
Future<void> _dokun(WidgetTester tester, Key anahtar) async {
  final bulucu = find.byKey(anahtar);
  await tester.ensureVisible(bulucu);
  await tester.pumpAndSettle();
  await tester.tap(bulucu);
  await tester.pumpAndSettle();
}

/// Açılır listeyi açıp verilen seçeneği seçer.
Future<void> _sec(WidgetTester tester, Key anahtar, String secenek) async {
  await _dokun(tester, anahtar);
  await tester.tap(find.text(secenek).last);
  await tester.pumpAndSettle();
}

/// Listede eski, detayda (GET {id}) güncel veriyi döndüren kaynak.
class _GuncelDetayRepository extends OrnekVeriRepository {
  _GuncelDetayRepository()
    : super(
        kiyafetler: const [
          ClothingItem(
            id: 3,
            name: 'Listedeki Ad',
            category: 'Dış Giyim',
            categoryId: 4,
            color: 'Siyah',
            season: 'Kış',
            style: 'Klasik',
          ),
        ],
      );

  int detayCagrisi = 0;

  @override
  Future<ClothingItem> kiyafetGetir(int id) async {
    detayCagrisi++;
    return const ClothingItem(
      id: 3,
      name: 'Sunucudaki Güncel Ad',
      category: 'Dış Giyim',
      categoryId: 4,
      color: 'Lacivert',
      season: 'Kış',
      style: 'Klasik',
    );
  }
}

/// Her kaydı 400 doğrulama hatasıyla reddeden veri kaynağı.
class _ReddedenRepository extends OrnekVeriRepository {
  @override
  Future<ClothingItem> kiyafetEkle(KiyafetFormVerisi veri) async {
    throw const ApiException(
      ApiHataTuru.dogrulama,
      durumKodu: 400,
      alanHatalari: {
        'CategoryId': ['Geçerli bir kategori seçiniz.'],
      },
    );
  }
}

/// Bellekte çalışan sahte yönetim servisi; kıyafeti olan kategori 409 verir.
class _SahteYonetim extends YonetimServisi {
  _SahteYonetim()
    : super(ApiClient(client: MockClient((_) async => http.Response('', 500))));

  final List<Category> _kategoriler = [
    const Category(id: 1, name: 'Üst Giyim', kiyafetSayisi: 3),
    const Category(id: 6, name: 'Boş Kategori', kiyafetSayisi: 0),
  ];

  @override
  Future<List<Category>> kategorileriGetir() async => List.of(_kategoriler);

  @override
  Future<Category> kategoriEkle(String ad) async {
    final yeni = Category(
      id: 10 + _kategoriler.length,
      name: ad,
      kiyafetSayisi: 0,
    );
    _kategoriler.add(yeni);
    return yeni;
  }

  @override
  Future<void> kategoriGuncelle(int id, String ad) async {}

  @override
  Future<void> kategoriSil(int id) async {
    final kategori = _kategoriler.firstWhere((k) => k.id == id);
    if ((kategori.kiyafetSayisi ?? 0) > 0) {
      throw const ApiException(
        ApiHataTuru.cakisma,
        durumKodu: 409,
        sunucuMesaji: 'Bu kategoride kıyafet bulunduğu için silinemez.',
      );
    }
    _kategoriler.remove(kategori);
  }
}

/// 6. HAFTA: Sunucusunda hiç kategori olmayan kaynak.
class _KategorisizRepository extends OrnekVeriRepository {
  _KategorisizRepository() : super(kiyafetler: const []);

  @override
  Future<List<Category>> kategorileriGetir() async => const [];
}

/// Fotoğraf yüklemeyi destekleyen ve yüklenen dosya adlarını kaydeden kaynak.
class _FotografliRepository extends OrnekVeriRepository {
  _FotografliRepository() : super(kiyafetler: const []);

  final List<String> yuklenenler = [];

  @override
  bool get fotografYuklenebilir => true;

  @override
  Future<ClothingItem> fotografYukle(
    int id,
    List<int> baytlar,
    String dosyaAdi,
  ) async {
    yuklenenler.add(dosyaAdi);
    return kiyafetGetir(id);
  }
}

/// Testlerde sunucuya gitmeyen sahte oturum servisi.
class _SahteOturum extends OturumServisi {
  _SahteOturum({
    this.girisHatasi,
    bool girisYapilmis = false,
    this.yonetici = false,
  }) : _girisYapildi = girisYapilmis,
       super(
         ApiClient(client: MockClient((_) async => http.Response('', 500))),
       );

  final ApiException? girisHatasi;
  final bool yonetici;
  bool _girisYapildi;
  int girisCagrisi = 0;
  int kayitCagrisi = 0;

  /// Uygulamanın verdiği "oturum süresi doldu" bildirimi.
  void Function()? sureDolduBildirimi;

  @override
  bool get girisYapildi => _girisYapildi;

  @override
  HesapBilgisi? get hesap => null;

  @override
  Future<HesapBilgisi> hesapBilgisiniGetir() async => HesapBilgisi(
    id: yonetici ? 2 : 1,
    ad: yonetici ? 'Yönetici Hesap' : 'Can Özdüzen',
    eposta: yonetici ? 'admin@ornek.com' : 'can@ornek.com',
    roller: [yonetici ? 'Admin' : 'User'],
  );

  @override
  void oturumSuresiDolunca(void Function() bildirim) {
    sureDolduBildirimi = () {
      _girisYapildi = false;
      bildirim();
    };
  }

  @override
  Future<void> girisYap({required String eposta, required String sifre}) async {
    girisCagrisi++;
    final hata = girisHatasi;
    if (hata != null) throw hata;
    _girisYapildi = true;
  }

  @override
  Future<void> kayitOl({
    required String kullaniciAdi,
    required String eposta,
    required String sifre,
    required String sifreTekrari,
  }) async {
    kayitCagrisi++;
  }

  @override
  Future<void> cikisYap() async => _girisYapildi = false;
}

/// Testlerde sırayla verilen yanıtları döndüren sahte veri kaynağı.
class _SahteRepository extends KiyafetRepository {
  _SahteRepository(this._yanitlar);

  final List<Future<List<ClothingItem>> Function()> _yanitlar;
  int cagriSayisi = 0;

  @override
  String get kaynakAdi => 'Sahte API';

  @override
  Future<List<ClothingItem>> kiyafetleriGetir() => _yanitlar[cagriSayisi++]();
}
