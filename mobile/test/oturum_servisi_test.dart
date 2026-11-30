import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/kiyafet_repository.dart';
import 'package:digital_gardrop_mobile/services/oturum_servisi.dart';

// 4. HAFTA: Giris / kayit akisi testleri.
// MockClient, web projesindeki ASP.NET Core formlarinin davranisini taklit
// eder: form sayfasi gizli antiforgery alani ve cerezi verir, basarili
// gonderimde 302 doner.

const _token = 'CfDJ8-test-anahtari';
const _antiforgeryCerezi = '.AspNetCore.Antiforgery.abc';

http.Response _formSayfasi() => http.Response(
  '<form method="post">'
  '<input name="__RequestVerificationToken" type="hidden" value="$_token" />'
  '</form>',
  200,
  headers: {'set-cookie': '$_antiforgeryCerezi=cerez; path=/; httponly'},
);

/// Gerçek backend gibi davranan sahte sunucu.
class _SahteBackend {
  final istekler = <http.Request>[];
  bool girisBasarili = true;
  bool kayitBasarili = true;
  bool tokenVer = true;

  MockClient get istemci => MockClient((istek) async {
    istekler.add(istek);
    final yol = istek.url.path;

    if (istek.method == 'GET' &&
        (yol == OturumServisi.girisYolu || yol == OturumServisi.kayitYolu)) {
      return tokenVer ? _formSayfasi() : http.Response('<p>form yok</p>', 200);
    }

    if (istek.method == 'POST') {
      final alanlar = istek.bodyFields;
      final cerez = istek.headers['Cookie'] ?? '';
      if (alanlar['__RequestVerificationToken'] != _token ||
          !cerez.contains(_antiforgeryCerezi)) {
        return http.Response('Bad Request', 400);
      }
      if (yol == OturumServisi.girisYolu) {
        return girisBasarili
            ? http.Response(
                '',
                302,
                headers: {
                  'location': '/',
                  'set-cookie':
                      '${ApiClient.oturumCerezAdi}=oturum123; path=/; httponly',
                },
              )
            : http.Response('<p>E-posta veya sifre hatali.</p>', 200);
      }
      if (yol == OturumServisi.kayitYolu) {
        return kayitBasarili
            ? http.Response('', 302, headers: {'location': '/Account/Login'})
            : http.Response('<p>Kayitli</p>', 200);
      }
    }

    if (yol == '/api/clothingitems') {
      final cerez = istek.headers['Cookie'] ?? '';
      if (!cerez.contains('${ApiClient.oturumCerezAdi}=oturum123')) {
        return http.Response('', 401);
      }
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

  test('başarılı giriş formu doğru alanlarla gönderir ve oturum açar', () async {
    expect(oturum.girisYapildi, isFalse);

    await oturum.girisYap(eposta: ' demo@ornek.com ', sifre: 'Demo1234!');

    expect(oturum.girisYapildi, isTrue);
    final post = backend.istekler.firstWhere((i) => i.method == 'POST');
    expect(post.url.path, '/Account/Login');
    expect(post.bodyFields['Email'], 'demo@ornek.com');
    expect(post.bodyFields['Password'], 'Demo1234!');
    expect(post.bodyFields['__RequestVerificationToken'], _token);
    expect(post.followRedirects, isFalse);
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

  test('hatalı şifre -> girisBasarisiz ve oturum açılmaz', () async {
    backend.girisBasarili = false;

    await expectLater(
      oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'yanlis'),
      _apiHatasi(ApiHataTuru.girisBasarisiz),
    );
    expect(oturum.girisYapildi, isFalse);
  });

  test('formda güvenlik anahtarı yoksa geçersiz veri hatası', () async {
    backend.tokenVer = false;

    await expectLater(
      oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!'),
      _apiHatasi(ApiHataTuru.gecersizVeri),
    );
  });

  test('başarılı kayıt doğru alanları gönderir', () async {
    await oturum.kayitOl(
      kullaniciAdi: 'Can',
      eposta: 'can@ornek.com',
      sifre: 'Sifre1234',
      sifreTekrari: 'Sifre1234',
    );

    final post = backend.istekler.firstWhere((i) => i.method == 'POST');
    expect(post.url.path, '/Account/Register');
    expect(post.bodyFields['DisplayName'], 'Can');
    expect(post.bodyFields['Email'], 'can@ornek.com');
    expect(post.bodyFields['ConfirmPassword'], 'Sifre1234');
    // Kayit oturum acmaz; kullanici ardindan giris yapar.
    expect(oturum.girisYapildi, isFalse);
  });

  test('başarısız kayıt -> kayitBasarisiz', () async {
    backend.kayitBasarili = false;

    await expectLater(
      oturum.kayitOl(
        kullaniciAdi: 'Can',
        eposta: 'can@ornek.com',
        sifre: 'Sifre1234',
        sifreTekrari: 'Sifre1234',
      ),
      _apiHatasi(ApiHataTuru.kayitBasarisiz),
    );
  });

  test('çıkış yapınca oturum kapanır', () async {
    await oturum.girisYap(eposta: 'demo@ornek.com', sifre: 'Demo1234!');
    oturum.cikisYap();

    expect(oturum.girisYapildi, isFalse);
    await expectLater(
      ApiKiyafetRepository(api).kiyafetleriGetir(),
      _apiHatasi(ApiHataTuru.yetkisiz),
    );
  });
}
