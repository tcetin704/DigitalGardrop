import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/kiyafet_repository.dart';
import 'package:digital_gardrop_mobile/services/oturum_servisi.dart';

// 6. HAFTA: JSON hesap API'si ile giris / kayit / cikis testleri.
// MockClient, web projesindeki AccountApiController'in davranisini taklit
// eder: basarili giriste 200 + hesap JSON'u + Identity cerezi, hatali
// bilgide 401, kilitli hesapta 423 ve ProblemDetails mesaji.

const _oturumCerezi = '${ApiClient.oturumCerezAdi}=oturum123';
const _antiforgeryAnahtari = 'af-anahtar';

http.Response _json(Object? veri, int kod, {Map<String, String>? basliklar}) =>
    http.Response.bytes(
      utf8.encode(jsonEncode(veri)),
      kod,
      headers: {'content-type': 'application/json; charset=utf-8', ...?basliklar},
    );

/// Gerçek backend gibi davranan sahte sunucu.
class _SahteBackend {
  final istekler = <http.Request>[];
  int girisKodu = 200;
  bool cerezVer = true;
  int kayitKodu = 201;
  int cikisKodu = 204;

  bool _oturumlu(http.Request istek) =>
      (istek.headers['Cookie'] ?? '').contains(_oturumCerezi);

  MockClient get istemci => MockClient((istek) async {
    istekler.add(istek);
    final yol = istek.url.path;

    if (istek.method == 'POST' && yol == OturumServisi.girisYolu) {
      return switch (girisKodu) {
        200 => _json(
          {
            'id': 1,
            'displayName': 'Demo',
            'email': 'demo@ornek.com',
            'roles': ['User'],
            'isAdmin': false,
          },
          200,
          basliklar: cerezVer
              ? {'set-cookie': '$_oturumCerezi; path=/; httponly'}
              : null,
        ),
        401 => _json({'title': 'E-posta veya sifre hatali.'}, 401),
        423 => _json({'title': 'Cok fazla hatali giris yaptiniz.'}, 423),
        _ => http.Response('', girisKodu),
      };
    }

    if (istek.method == 'POST' && yol == OturumServisi.kayitYolu) {
      if (kayitKodu == 400) {
        return _json({
          'title': 'One or more validation errors occurred.',
          'status': 400,
          'errors': {
            'Email': ['Bu e-posta adresi zaten kayitli.'],
          },
        }, 400);
      }
      return _json({'id': 2, 'email': 'can@ornek.com'}, kayitKodu);
    }

    if (yol == '/api/clothingitems/antiforgery-token') {
      if (!_oturumlu(istek)) return http.Response('', 401);
      return _json({'requestToken': _antiforgeryAnahtari}, 200);
    }

    if (istek.method == 'POST' && yol == OturumServisi.cikisYolu) {
      if (!_oturumlu(istek)) return http.Response('', 401);
      if (istek.headers[ApiClient.antiforgeryBaslikAdi] !=
          _antiforgeryAnahtari) {
        return http.Response('', 400);
      }
      return http.Response(
        '',
        cikisKodu,
        headers: {
          'set-cookie':
              '${ApiClient.oturumCerezAdi}=; expires=Thu, 01 Jan 1970 '
              '00:00:00 GMT; path=/',
        },
      );
    }

    if (yol == '/api/clothingitems') {
      if (!_oturumlu(istek)) return http.Response('', 401);
      return http.Response('[{"id": 1, "name": "Ceket"}]', 200);
    }
    return http.Response('', 404);
  });
}

Matcher _apiHatasi(ApiHataTuru tur) =>
    throwsA(isA<ApiException>().having((h) => h.tur, 'tur', tur));

void main() {
  late _SahteBackend backend;
  late ApiClient api;
  late OturumServisi oturum;

  setUp(() {
    backend = _SahteBackend();
    api = ApiClient(client: backend.istemci, tabanAdres: 'http://test:5038');
    oturum = OturumServisi(api);
  });

  test('giriş JSON gövdesiyle /api/account/login adresine gider', () async {
    expect(oturum.girisYapildi, isFalse);

    await oturum.girisYap(eposta: ' demo@ornek.com ', sifre: 'Demo1234!');

    expect(oturum.girisYapildi, isTrue);
    final post = backend.istekler.single;
    expect(post.method, 'POST');
    expect(post.url.path, '/api/account/login');
    expect(post.headers['Content-Type'], startsWith('application/json'));
    expect(jsonDecode(post.body), {
      'email': 'demo@ornek.com',
      'password': 'Demo1234!',
    });
    // Giris oturum oncesi oldugu icin antiforgery istenmez.
    expect(post.headers.containsKey(ApiClient.antiforgeryBaslikAdi), isFalse);
    expect(post.followRedirects, isFalse);
  });

  test('giriş yanıtındaki hesap bilgisi saklanır', () async {
    await oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!');

    expect(oturum.hesap?.ad, 'Demo');
    expect(oturum.hesap?.yoneticiMi, isFalse);
  });

  test('giriş sonrası kıyafet isteği oturum çereziyle başarılı olur', () async {
    final repo = ApiKiyafetRepository(api);

    await expectLater(
      repo.kiyafetleriGetir(),
      _apiHatasi(ApiHataTuru.yetkisiz),
    );

    await oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!');
    final liste = await repo.kiyafetleriGetir();

    expect(liste.single.name, 'Ceket');
  });

  test('hatalı şifre (401) -> girisBasarisiz ve sunucu mesajı', () async {
    backend.girisKodu = 401;

    await expectLater(
      oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'yanlis'),
      throwsA(
        isA<ApiException>()
            .having((h) => h.tur, 'tur', ApiHataTuru.girisBasarisiz)
            .having(
              (h) => h.kullaniciMesaji,
              'mesaj',
              'E-posta veya sifre hatali.',
            ),
      ),
    );
    expect(oturum.girisYapildi, isFalse);
  });

  test('kilitli hesap (423) -> girisBasarisiz ve kilit mesajı', () async {
    backend.girisKodu = 423;

    await expectLater(
      oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'yanlis'),
      throwsA(
        isA<ApiException>()
            .having((h) => h.tur, 'tur', ApiHataTuru.girisBasarisiz)
            .having((h) => h.kullaniciMesaji, 'mesaj', contains('Cok fazla')),
      ),
    );
  });

  test('sunucu çerez göndermezse geçersiz veri hatası', () async {
    backend.cerezVer = false;

    await expectLater(
      oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!'),
      _apiHatasi(ApiHataTuru.gecersizVeri),
    );
    expect(oturum.girisYapildi, isFalse);
  });

  test('sunucu hatası (500) olduğu gibi bildirilir', () async {
    backend.girisKodu = 500;

    await expectLater(
      oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!'),
      _apiHatasi(ApiHataTuru.sunucu),
    );
  });

  test('kayıt JSON gövdesiyle /api/account/register adresine gider', () async {
    await oturum.kayitOl(
      kullaniciAdi: ' Can ',
      eposta: 'can@ornek.com',
      sifre: 'Sifre1234',
      sifreTekrari: 'Sifre1234',
    );

    final post = backend.istekler.single;
    expect(post.url.path, '/api/account/register');
    expect(jsonDecode(post.body), {
      'displayName': 'Can',
      'email': 'can@ornek.com',
      'password': 'Sifre1234',
      'confirmPassword': 'Sifre1234',
    });
    // Kayit oturum acmaz; kullanici ardindan giris yapar.
    expect(oturum.girisYapildi, isFalse);
  });

  test('kayıtlı e-posta -> sunucunun alan mesajı gösterilir', () async {
    backend.kayitKodu = 400;

    await expectLater(
      oturum.kayitOl(
        kullaniciAdi: 'Can',
        eposta: 'can@ornek.com',
        sifre: 'Sifre1234',
        sifreTekrari: 'Sifre1234',
      ),
      throwsA(
        isA<ApiException>()
            .having((h) => h.tur, 'tur', ApiHataTuru.dogrulama)
            .having(
              (h) => h.kullaniciMesaji,
              'mesaj',
              'Bu e-posta adresi zaten kayitli.',
            ),
      ),
    );
  });

  test('çıkış sunucuya antiforgery ile gider ve oturum kapanır', () async {
    await oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!');
    await oturum.cikisYap();

    final cikis = backend.istekler.lastWhere(
      (i) => i.url.path == OturumServisi.cikisYolu,
    );
    expect(cikis.method, 'POST');
    expect(cikis.headers[ApiClient.antiforgeryBaslikAdi], _antiforgeryAnahtari);
    expect(cikis.headers['Cookie'], contains(_oturumCerezi));

    expect(oturum.girisYapildi, isFalse);
    expect(oturum.hesap, isNull);
    await expectLater(
      ApiKiyafetRepository(api).kiyafetleriGetir(),
      _apiHatasi(ApiHataTuru.yetkisiz),
    );
  });

  test('sunucuya ulaşılamasa da çıkışta yerel oturum kapanır', () async {
    await oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!');
    backend.cikisKodu = 500;

    await oturum.cikisYap();

    expect(oturum.girisYapildi, isFalse);
  });

  test('çıkışta 401 "oturum süresi doldu" bildirimi göndermez', () async {
    // Giris basarili, sonra sunucu oturumu dusurmus: diger istekler 401.
    final api401 = ApiClient(
      client: MockClient((istek) async {
        if (istek.url.path == OturumServisi.girisYolu) {
          return _json(
            {'id': 1, 'email': 'demo@ornek.com'},
            200,
            basliklar: {'set-cookie': '$_oturumCerezi; path=/'},
          );
        }
        return http.Response('', 401);
      }),
      tabanAdres: 'http://test:5038',
    );
    var bildirim = 0;
    final oturum401 = OturumServisi(api401)
      ..oturumSuresiDolunca(() => bildirim++);
    await oturum401.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!');

    await oturum401.cikisYap();

    expect(oturum401.girisYapildi, isFalse);
    expect(bildirim, 0);
  });
}
