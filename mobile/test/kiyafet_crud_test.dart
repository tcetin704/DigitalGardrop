import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/data/secenekler.dart';
import 'package:digital_gardrop_mobile/models/kiyafet_form_verisi.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/kiyafet_repository.dart';

// 5. HAFTA: Kiyafet CRUD testleri (MockClient ile ASP.NET Core taklidi).

const _taban = 'http://test:5038';

const _veri = KiyafetFormVerisi(
  name: 'Yeşil Kazak',
  categoryId: 1,
  color: 'Yeşil',
  season: 'Kış',
  style: 'Günlük',
);

http.Response _json(Object veri, [int kod = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(veri)), kod);

Matcher _apiHatasi(ApiHataTuru tur) =>
    throwsA(isA<ApiException>().having((h) => h.tur, 'tur', tur));

/// Antiforgery anahtarını veren ve diğer istekleri [islem]'e bırakan istemci.
({ApiKiyafetRepository repo, List<http.Request> istekler}) _kur(
  Future<http.Response> Function(http.Request istek) islem, {
  List<String> anahtarlar = const ['anahtar-1'],
}) {
  final istekler = <http.Request>[];
  var anahtarSirasi = 0;
  final api = ApiClient(
    tabanAdres: _taban,
    client: MockClient((istek) async {
      istekler.add(istek);
      if (istek.url.path == '/api/clothingitems/antiforgery-token') {
        final anahtar = anahtarlar[anahtarSirasi.clamp(0, anahtarlar.length - 1)];
        anahtarSirasi++;
        return _json({'requestToken': anahtar});
      }
      return islem(istek);
    }),
  );
  return (repo: ApiKiyafetRepository(api), istekler: istekler);
}

void main() {
  group('ApiKiyafetRepository CRUD', () {
    test('ekleme: antiforgery başlığı ve JSON gövdesiyle POST gönderir', () async {
      final kurulum = _kur(
        (istek) async => _json({
          'id': 42,
          'name': 'Yeşil Kazak',
          'category': 'Üst Giyim',
          'categoryId': 1,
          'color': 'Yeşil',
          'season': 'Kış',
          'style': 'Günlük',
        }, 201),
      );

      final eklenen = await kurulum.repo.kiyafetEkle(_veri);

      final post = kurulum.istekler.last;
      expect(post.method, 'POST');
      expect(post.url.path, '/api/clothingitems');
      expect(post.headers[ApiClient.antiforgeryBaslikAdi], 'anahtar-1');
      expect(post.headers['Content-Type'], contains('application/json'));
      expect(jsonDecode(post.body), {
        'name': 'Yeşil Kazak',
        'categoryId': 1,
        'color': 'Yeşil',
        'season': 'Kış',
        'style': 'Günlük',
        'imageUrl': null,
      });
      expect(eklenen.id, 42);
      expect(eklenen.category, 'Üst Giyim');
    });

    test('antiforgery anahtarı ikinci istekte tekrar alınmaz', () async {
      final kurulum = _kur((istek) async => http.Response('', 204));

      await kurulum.repo.kiyafetSil(1);
      await kurulum.repo.kiyafetSil(2);

      final anahtarIstekleri = kurulum.istekler.where(
        (i) => i.url.path.endsWith('antiforgery-token'),
      );
      expect(anahtarIstekleri, hasLength(1));
    });

    test('anahtar reddedilirse yenisiyle bir kez daha dener', () async {
      var deneme = 0;
      final kurulum = _kur((istek) async {
        deneme++;
        // Ilk denemede sunucu anahtari reddeder (errors alani olmayan 400).
        return deneme == 1
            ? _json({'title': 'Bad Request', 'status': 400}, 400)
            : http.Response('', 204);
      }, anahtarlar: ['eski', 'yeni']);

      await kurulum.repo.kiyafetSil(5);

      final silmeler = kurulum.istekler.where((i) => i.method == 'DELETE');
      expect(silmeler.map((i) => i.headers[ApiClient.antiforgeryBaslikAdi]), [
        'eski',
        'yeni',
      ]);
    });

    test('400 doğrulama hatası alan mesajlarıyla birlikte döner', () async {
      final kurulum = _kur(
        (istek) async => _json({
          'title': 'One or more validation errors occurred.',
          'status': 400,
          'errors': {
            'Name': ['Kıyafet adı zorunludur.'],
            'CategoryId': ['Geçerli bir kategori seçiniz.'],
          },
        }, 400),
      );

      try {
        await kurulum.repo.kiyafetEkle(_veri);
        fail('ApiException bekleniyordu');
      } on ApiException catch (hata) {
        expect(hata.tur, ApiHataTuru.dogrulama);
        expect(hata.alanHatalari.keys, containsAll(['Name', 'CategoryId']));
        expect(hata.kullaniciMesaji, contains('Kıyafet adı zorunludur.'));
        expect(hata.kullaniciMesaji, contains('Geçerli bir kategori seçiniz.'));
      }
      // Dogrulama hatasinda tekrar denenmez.
      expect(kurulum.istekler.where((i) => i.method == 'POST'), hasLength(1));
    });

    test('düzenleme: PUT gönderir, görsel adresi göreli biçimde gider', () async {
      final kurulum = _kur((istek) async => http.Response('', 204));

      await kurulum.repo.kiyafetGuncelle(
        7,
        _veri.copyWith(imageUrl: '$_taban/uploads/clothing/3/kazak.jpg'),
      );

      final put = kurulum.istekler.last;
      expect(put.method, 'PUT');
      expect(put.url.path, '/api/clothingitems/7');
      expect(jsonDecode(put.body)['imageUrl'], '/uploads/clothing/3/kazak.jpg');
    });

    test('detay: GET {id} kaydı ve tam görsel adresini döndürür', () async {
      final kurulum = _kur(
        (istek) async => _json({
          'id': 7,
          'name': 'Kazak',
          'imageUrl': '/uploads/clothing/3/kazak.jpg',
        }),
      );

      final kiyafet = await kurulum.repo.kiyafetGetir(7);

      expect(kurulum.istekler.last.url.path, '/api/clothingitems/7');
      expect(kiyafet.imageUrl, '$_taban/uploads/clothing/3/kazak.jpg');
    });

    test('silme: DELETE gönderir; olmayan kayıt 404 verir', () async {
      final kurulum = _kur(
        (istek) async => istek.url.path.endsWith('/9')
            ? http.Response('', 404)
            : http.Response('', 204),
      );

      await kurulum.repo.kiyafetSil(1);
      expect(kurulum.istekler.last.method, 'DELETE');

      await expectLater(
        kurulum.repo.kiyafetSil(9),
        _apiHatasi(ApiHataTuru.bulunamadi),
      );
    });

    test('bağlantı yoksa yazma isteği bağlantı hatası verir', () async {
      final repo = ApiKiyafetRepository(
        ApiClient(
          tabanAdres: _taban,
          client: MockClient(
            (istek) async => throw http.ClientException('kapalı', istek.url),
          ),
        ),
      );

      await expectLater(
        repo.kiyafetEkle(_veri),
        _apiHatasi(ApiHataTuru.baglanti),
      );
    });
  });

  group('kategorileriGetir', () {
    test('/api/categories yoksa (404) sabit kategorilere döner', () async {
      final kurulum = _kur((istek) async => http.Response('', 404));
      expect(await kurulum.repo.kategorileriGetir(), varsayilanKategoriler);
    });

    test('uç nokta eklendiğinde gerçek listeyi kullanır', () async {
      final kurulum = _kur(
        (istek) async => _json([
          {'id': 1, 'name': 'Üst Giyim'},
          {'id': 6, 'name': 'Çanta'},
        ]),
      );

      final liste = await kurulum.repo.kategorileriGetir();
      expect(liste.map((k) => k.name).toList(), ['Üst Giyim', 'Çanta']);
    });

    test('sunucu boş liste dönerse sabit kategorilere dönülmez', () async {
      final kurulum = _kur((istek) async => _json(<Object>[]));
      expect(await kurulum.repo.kategorileriGetir(), isEmpty);
    });

    test('liste olmayan yanıt geçersiz veri hatası verir', () async {
      final kurulum = _kur((istek) async => _json({'hata': true}));
      await expectLater(
        kurulum.repo.kategorileriGetir(),
        _apiHatasi(ApiHataTuru.gecersizVeri),
      );
    });

    test('bağlantı hatası yutulmaz', () async {
      final kurulum = _kur(
        (istek) async => throw http.ClientException('kapalı', istek.url),
      );
      await expectLater(
        kurulum.repo.kategorileriGetir(),
        _apiHatasi(ApiHataTuru.baglanti),
      );
    });
  });

  group('OrnekVeriRepository (bellekte CRUD)', () {
    test('ekle, getir, güncelle, sil', () async {
      final repo = OrnekVeriRepository(kiyafetler: const []);

      final eklenen = await repo.kiyafetEkle(_veri);
      expect(eklenen.category, 'Üst Giyim');
      expect(await repo.kiyafetleriGetir(), hasLength(1));

      await repo.kiyafetGuncelle(
        eklenen.id,
        const KiyafetFormVerisi(
          name: 'Kaban',
          categoryId: 4,
          color: 'Lacivert',
          season: 'Kış',
          style: 'Resmi',
        ),
      );
      final guncel = await repo.kiyafetGetir(eklenen.id);
      expect(guncel.name, 'Kaban');
      expect(guncel.category, 'Dış Giyim');

      await repo.kiyafetSil(eklenen.id);
      expect(await repo.kiyafetleriGetir(), isEmpty);
      await expectLater(
        repo.kiyafetSil(eklenen.id),
        _apiHatasi(ApiHataTuru.bulunamadi),
      );
    });

    test('geçersiz kategori doğrulama hatası verir', () async {
      final repo = OrnekVeriRepository(kiyafetler: const []);
      await expectLater(
        repo.kiyafetEkle(
          const KiyafetFormVerisi(
            name: 'Şapka',
            categoryId: 99,
            color: 'Bej',
            season: 'Yaz',
            style: 'Günlük',
          ),
        ),
        _apiHatasi(ApiHataTuru.dogrulama),
      );
    });
  });
}
