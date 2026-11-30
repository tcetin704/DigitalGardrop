import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/logic/form_dogrulama.dart';
import 'package:digital_gardrop_mobile/logic/gardirop_islemleri.dart';
import 'package:digital_gardrop_mobile/models/clothing_item.dart';
import 'package:digital_gardrop_mobile/models/hesap_bilgisi.dart';
import 'package:digital_gardrop_mobile/services/api_ayarlari.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/kiyafet_repository.dart';
import 'package:digital_gardrop_mobile/services/oturum_servisi.dart';
import 'package:digital_gardrop_mobile/services/yonetim_servisi.dart';

// 6. HAFTA: Hesap bilgisi, roller, oturum suresi, yonetim ve fotograf testleri.

const _taban = 'http://test:5038';

http.Response _json(Object veri, [int kod = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(veri)), kod);

Matcher _apiHatasi(ApiHataTuru tur) =>
    throwsA(isA<ApiException>().having((h) => h.tur, 'tur', tur));

/// Oturum çerezi verilmiş bir istemci; istekleri [islem]'e bırakır.
/// Antiforgery anahtarı otomatik verilir.
({ApiClient api, List<http.Request> istekler}) _oturumluIstemci(
  Future<http.Response> Function(http.Request istek) islem,
) {
  final istekler = <http.Request>[];
  var ilkIstek = true;
  final api = ApiClient(
    tabanAdres: _taban,
    client: MockClient((istek) async {
      istekler.add(istek);
      // Ilk yanit oturum cerezini verir (giris yapilmis gibi).
      final cerez = ilkIstek
          ? {'set-cookie': '${ApiClient.oturumCerezAdi}=oturum; path=/'}
          : <String, String>{};
      ilkIstek = false;
      if (istek.url.path.endsWith('antiforgery-token')) {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'requestToken': 'anahtar'})),
          200,
          headers: cerez,
        );
      }
      final yanit = await islem(istek);
      return http.Response.bytes(
        yanit.bodyBytes,
        yanit.statusCode,
        headers: {...yanit.headers, ...cerez},
      );
    }),
  );
  return (api: api, istekler: istekler);
}

void main() {
  group('HesapBilgisi', () {
    test('tam JSON çözülür, Admin rolü tanınır', () {
      final hesap = HesapBilgisi.fromJson({
        'id': 2,
        'displayName': 'Can Özdüzen',
        'email': 'can@ornek.com',
        'roles': ['Admin'],
        'isAdmin': true,
      });
      expect(hesap.id, 2);
      expect(hesap.ad, 'Can Özdüzen');
      expect(hesap.yoneticiMi, isTrue);
      expect(hesap.basHarfler, 'CÖ');
    });

    test('ad yoksa e-postadan üretilir, yalnızca isAdmin de yeterlidir', () {
      final hesap = HesapBilgisi.fromJson({
        'id': 3,
        'email': 'taner@ornek.com',
        'isAdmin': true,
      });
      expect(hesap.ad, 'taner');
      expect(hesap.yoneticiMi, isTrue);
      expect(hesap.basHarfler, 'T');
    });

    test('normal kullanıcı yönetici değildir; e-posta zorunludur', () {
      final hesap = HesapBilgisi.fromJson({
        'id': 1,
        'displayName': 'Demo',
        'email': 'demo@ornek.com',
        'roles': ['User'],
      });
      expect(hesap.yoneticiMi, isFalse);
      expect(() => HesapBilgisi.fromJson({'id': 1}), throwsFormatException);
    });
  });

  group('oturum ve yetki durumları', () {
    test('oturum açıkken 401 -> oturum süresi doldu, bildirim, çerez silinir', () async {
      var bildirim = 0;
      final kurulum = _oturumluIstemci((istek) async => http.Response('', 401));
      kurulum.api.oturumSuresiDoldu = () => bildirim++;

      // Ilk istek cerezi verir ama 401 doner; cerez kaydedildikten sonra
      // durum kontrol edilir.
      await expectLater(
        kurulum.api.getJson('/api/clothingitems'),
        _apiHatasi(ApiHataTuru.oturumSuresiDoldu),
      );
      expect(bildirim, 1);
      expect(kurulum.api.oturumVar, isFalse);
    });

    test('hiç oturum yokken 401 -> yetkisiz, bildirim yok', () async {
      var bildirim = 0;
      final api = ApiClient(
        tabanAdres: _taban,
        client: MockClient((_) async => http.Response('', 401)),
      )..oturumSuresiDoldu = () => bildirim++;

      await expectLater(
        api.getJson('/api/clothingitems'),
        _apiHatasi(ApiHataTuru.yetkisiz),
      );
      expect(bildirim, 0);
    });

    test('403 -> yasak; oturum kapanmaz', () async {
      final kurulum = _oturumluIstemci((istek) async => http.Response('', 403));
      await expectLater(
        kurulum.api.getJson('/api/categories'),
        _apiHatasi(ApiHataTuru.yasak),
      );
      expect(kurulum.api.oturumVar, isTrue);
    });

    test('409 -> çakışma, sunucunun açıklamasıyla', () async {
      final kurulum = _oturumluIstemci(
        (istek) async => _json({
          'title': 'Kategori silinemedi.',
          'detail': 'Bu kategoride kıyafet bulunduğu için silinemez.',
          'status': 409,
        }, 409),
      );
      try {
        await kurulum.api.deleteIstegi('/api/categories/1');
        fail('ApiException bekleniyordu');
      } on ApiException catch (hata) {
        expect(hata.tur, ApiHataTuru.cakisma);
        expect(
          hata.kullaniciMesaji,
          'Bu kategoride kıyafet bulunduğu için silinemez.',
        );
      }
    });

    test('OturumServisi hesap bilgisini alır, çıkışta temizler', () async {
      final kurulum = _oturumluIstemci(
        (istek) async => _json({
          'id': 1,
          'displayName': 'Demo',
          'email': 'demo@ornek.com',
          'roles': ['User'],
        }),
      );
      final oturum = OturumServisi(kurulum.api);

      final hesap = await oturum.hesapBilgisiniGetir();
      expect(kurulum.istekler.single.url.path, '/api/account/me');
      expect(hesap.ad, 'Demo');
      expect(oturum.hesap, same(hesap));

      await oturum.cikisYap();
      expect(oturum.hesap, isNull);
      expect(oturum.girisYapildi, isFalse);
    });
  });

  group('fotoğraf yükleme', () {
    test('multipart isteği antiforgery başlığı ve "file" alanıyla gider', () async {
      final kurulum = _oturumluIstemci(
        (istek) async => _json({
          'id': 7,
          'name': 'Ceket',
          'imageUrl': '/uploads/clothing/1/0123456789abcdef0123456789abcdef.jpg',
        }),
      );
      final repo = ApiKiyafetRepository(kurulum.api);

      final kiyafet = await repo.fotografYukle(7, [1, 2, 3], 'ceket.jpg');

      final post = kurulum.istekler.last;
      expect(post.method, 'POST');
      expect(post.url.path, '/api/clothingitems/7/image');
      expect(post.headers[ApiClient.antiforgeryBaslikAdi], 'anahtar');
      expect(post.headers['content-type'], startsWith('multipart/form-data'));
      final govde = latin1.decode(post.bodyBytes);
      expect(govde, contains('name="file"'));
      expect(govde, contains('filename="ceket.jpg"'));
      expect(
        kiyafet.imageUrl,
        '$_taban/uploads/clothing/1/0123456789abcdef0123456789abcdef.jpg',
      );
    });

    test('sunucu dosyayı reddederse doğrulama hatası döner', () async {
      final kurulum = _oturumluIstemci(
        (istek) async => _json({
          'status': 400,
          'errors': {
            'file': ['Yalnızca JPG, PNG ve WEBP fotoğrafları yükleyebilirsiniz.'],
          },
        }, 400),
      );
      await expectLater(
        ApiKiyafetRepository(kurulum.api).fotografYukle(7, [1], 'a.gif'),
        _apiHatasi(ApiHataTuru.dogrulama),
      );
    });
  });

  group('YonetimServisi', () {
    test('kategoriler kıyafet sayılarıyla çözülür', () async {
      final kurulum = _oturumluIstemci(
        (istek) async => _json([
          {'id': 1, 'name': 'Üst Giyim', 'itemCount': 3},
          {'id': 6, 'name': 'Çanta', 'itemCount': 0},
        ]),
      );
      final liste = await YonetimServisi(kurulum.api).kategorileriGetir();
      expect(liste.map((k) => k.kiyafetSayisi).toList(), [3, 0]);
    });

    test('ekleme, yeniden adlandırma ve silme doğru isteği gönderir', () async {
      final kurulum = _oturumluIstemci((istek) async {
        if (istek.method == 'POST') {
          return _json({'id': 6, 'name': 'Çanta', 'itemCount': 0}, 201);
        }
        return http.Response('', 204);
      });
      final yonetim = YonetimServisi(kurulum.api);

      final eklenen = await yonetim.kategoriEkle('  Çanta ');
      await yonetim.kategoriGuncelle(6, 'Çantalar');
      await yonetim.kategoriSil(6);

      final yazmalar = kurulum.istekler
          .where((i) => !i.url.path.endsWith('antiforgery-token'))
          .toList();
      expect(yazmalar.map((i) => '${i.method} ${i.url.path}').toList(), [
        'POST /api/categories',
        'PUT /api/categories/6',
        'DELETE /api/categories/6',
      ]);
      expect(jsonDecode(yazmalar[0].body), {'name': 'Çanta'});
      expect(jsonDecode(yazmalar[1].body), {'name': 'Çantalar'});
      expect(eklenen.id, 6);
      expect(
        yazmalar.every((i) => i.headers[ApiClient.antiforgeryBaslikAdi] != null),
        isTrue,
      );
    });

    test('yönetici olmayan kullanıcı 403 alır', () async {
      final kurulum = _oturumluIstemci((istek) async => http.Response('', 403));
      await expectLater(
        YonetimServisi(kurulum.api).kategoriEkle('Çanta'),
        _apiHatasi(ApiHataTuru.yasak),
      );
    });
  });

  group('form kuralları (6. hafta)', () {
    test('kategori adı 2–50 karakter', () {
      expect(kategoriAdiDogrula(' '), 'Kategori adı zorunludur.');
      expect(kategoriAdiDogrula('A'), isNotNull);
      expect(kategoriAdiDogrula('a' * 51), isNotNull);
      expect(kategoriAdiDogrula('Çanta'), isNull);
    });

    test('fotoğraf türü ve boyutu', () {
      expect(fotografDogrula('a.jpg', 100), isNull);
      expect(fotografDogrula('A.WEBP', 100), isNull);
      expect(fotografDogrula('a.gif', 100), contains('JPG'));
      expect(fotografDogrula('dosya', 100), isNotNull);
      expect(fotografDogrula('a.png', 0), isNotNull);
      expect(fotografDogrula('a.png', enBuyukFotografBoyutu + 1), contains('5 MB'));
    });
  });

  test('alanaGoreSay en çoktan en aza sıralar', () {
    ClothingItem kiyafet(int id, String mevsim) => ClothingItem(
      id: id,
      name: 'K$id',
      category: 'Üst Giyim',
      color: 'Siyah',
      season: mevsim,
      style: 'Günlük',
    );
    final sayilar = alanaGoreSay([
      kiyafet(1, 'Yaz'),
      kiyafet(2, 'Kış'),
      kiyafet(3, 'Kış'),
      kiyafet(4, 'Bahar'),
    ], (k) => k.season);

    expect(sayilar.keys.toList(), ['Kış', 'Bahar', 'Yaz']);
    expect(sayilar['Kış'], 2);
  });

  group('HTTPS zorunluluğu (ApiAyarlari.adresiDogrula)', () {
    test('yayın sürümünde https adresi kabul edilir', () {
      expect(
        ApiAyarlari.adresiDogrula(
          'https://api.dijitalgardirop.com',
          yayinSurumu: true,
        ),
        'https://api.dijitalgardirop.com',
      );
    });

    test('yayın sürümünde http adresi reddedilir', () {
      expect(
        () => ApiAyarlari.adresiDogrula(
          'http://192.168.1.20:5038',
          yayinSurumu: true,
        ),
        throwsArgumentError,
      );
    });

    test('geliştirmede yerel http adresine izin verilir', () {
      expect(
        ApiAyarlari.adresiDogrula('http://10.0.2.2:5038', yayinSurumu: false),
        'http://10.0.2.2:5038',
      );
    });

    test('şemasız veya bozuk adres reddedilir', () {
      expect(
        () => ApiAyarlari.adresiDogrula('localhost:5038', yayinSurumu: false),
        throwsArgumentError,
      );
      expect(
        () => ApiAyarlari.adresiDogrula('', yayinSurumu: false),
        throwsArgumentError,
      );
    });
  });
}
