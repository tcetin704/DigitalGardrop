// ignore_for_file: avoid_print
//
// 4. HAFTA: SAHTE (MOCK) WEB API SUNUCUSU
//
// Gercek ASP.NET Core projesi (.NET 10) calistirilamadiginda mobil
// uygulamayi denemek icin kullanilir. Gercek backend'in davranisini taklit
// eder:
//   - GET  /Account/Login, /Account/Register : gizli antiforgery alanli form
//   - POST /Account/Login    : basariliysa 302 + "DigitalGardrop.Auth" cerezi
//   - POST /Account/Register : basariliysa 302 (giris sayfasina)
//   - GET  /api/clothingitems, /api/clothingitems/{id} : oturum ister;
//     oturum yoksa X-Requested-With basliginda 401, yoksa 302 doner.
//   - /api/categories gercek backend'de olmadigi icin burada da yoktur.
//
// Calistirma (mobile klasorunde):
//   dart run tool/mock_api_sunucu.dart            -> normal
//   dart run tool/mock_api_sunucu.dart bos        -> bos liste []
//   dart run tool/mock_api_sunucu.dart bozuk      -> gecersiz JSON
//   dart run tool/mock_api_sunucu.dart hata       -> HTTP 500
//   dart run tool/mock_api_sunucu.dart yavas      -> 12 sn gecikme (zaman asimi)
// Demo hesap: demo@dijitalgardirop.com / Demo1234!
// Durdurmak icin: Ctrl+C

import 'dart:convert';
import 'dart:io';
import 'dart:math';

const int port = 5038;
const String oturumCerezi = 'DigitalGardrop.Auth';
const String antiforgeryCerezi = '.AspNetCore.Antiforgery.Mock';
const String demoEposta = 'demo@dijitalgardirop.com';
const String demoSifre = 'Demo1234!';

/// e-posta -> sifre
final Map<String, String> kullanicilar = {demoEposta: demoSifre};

/// oturum anahtari -> e-posta
final Map<String, String> oturumlar = {};

/// Gecerli antiforgery anahtarlari.
final Set<String> antiforgeryAnahtarlari = {};

final Random _rastgele = Random.secure();

/// Demo kullanicinin kiyafetleri. Yeni kayit olan kullanicinin gardirobu
/// gercek backend'de oldugu gibi bos baslar.
const List<Map<String, Object?>> demoKiyafetleri = [
  {
    'id': 1,
    'name': 'Siyah Basic Tişört',
    'category': 'Üst Giyim',
    'categoryId': 1,
    'color': 'Siyah',
    'season': 'Yaz',
    'style': 'Günlük',
    'imageUrl': null,
    'userId': 1,
  },
  {
    'id': 2,
    'name': 'Mavi Kot Pantolon',
    'category': 'Alt Giyim',
    'categoryId': 2,
    'color': 'Mavi',
    'season': 'Dört Mevsim',
    'style': 'Günlük',
    'imageUrl': null,
    'userId': 1,
  },
  {
    'id': 3,
    'name': 'Beyaz Spor Ayakkabı',
    'category': 'Ayakkabı',
    'categoryId': 3,
    'color': 'Beyaz',
    'season': 'Dört Mevsim',
    'style': 'Spor',
    'imageUrl': null,
    'userId': 1,
  },
  {
    'id': 11,
    'name': 'Haki Yağmurluk (API)',
    'category': 'Dış Giyim',
    'categoryId': 4,
    'color': 'Haki',
    'season': 'Sonbahar',
    'style': 'Günlük',
    'imageUrl': '',
    'userId': 1,
  },
  // Eksik alanli kayit: uygulama "Belirtilmemiş" gostermeli.
  {'id': 12, 'name': 'Gümüş Kolye (eksik alanlı kayıt)', 'categoryId': 5},
  // Bozuk kayit (id yok): uygulama bu kaydi atlamali.
  {'name': 'Kimliksiz bozuk kayıt', 'color': 'Mor'},
];

Future<void> main(List<String> argumanlar) async {
  final mod = argumanlar.isEmpty ? 'normal' : argumanlar.first;
  const gecerliModlar = {'normal', 'bos', 'bozuk', 'hata', 'yavas'};

  if (!gecerliModlar.contains(mod)) {
    print('Bilinmeyen mod: $mod. Seçenekler: ${gecerliModlar.join(', ')}');
    exitCode = 64;
    return;
  }

  // anyIPv4: hem iOS Simulator (localhost) hem Android emulatoru
  // (10.0.2.2) bu sunucuya ulasabilir.
  final sunucu = await HttpServer.bind(InternetAddress.anyIPv4, port);
  print('Sahte API çalışıyor: http://localhost:$port  (mod: $mod)');
  print('Demo hesap: $demoEposta / $demoSifre');
  print('Durdurmak için Ctrl+C');

  // Her istek ayri islenir; yavas modda diger istekler beklemez.
  sunucu.listen((istek) => _istegiIsle(istek, mod));
}

Future<void> _istegiIsle(HttpRequest istek, String mod) async {
  final yol = istek.uri.path;
  print('${DateTime.now().toIso8601String()}  ${istek.method} $yol');

  final yanit = istek.response;

  try {
    if (yol == '/Account/Login' || yol == '/Account/Register') {
      if (istek.method == 'GET') {
        await _formSayfasi(yanit, yol);
      } else if (istek.method == 'POST') {
        await _formGonderimi(istek, yanit, yol);
      } else {
        await _metin(yanit, 405, 'Yalnızca GET ve POST desteklenir.');
      }
      return;
    }

    if (yol.startsWith('/api/clothingitems')) {
      await _kiyafetIstegi(istek, yanit, yol, mod);
      return;
    }

    await _json(yanit, 404, {'hata': 'Adres bulunamadı.'});
  } catch (hata) {
    print('  Sunucu hatası: $hata');
    await _json(yanit, 500, {'hata': 'Sahte sunucu hatası'});
  }
}

// GIRIS / KAYIT FORMLARI

Future<void> _formSayfasi(HttpResponse yanit, String yol) async {
  final anahtar = _yeniAnahtar();
  antiforgeryAnahtarlari.add(anahtar);
  yanit.headers.add(
    'set-cookie',
    '$antiforgeryCerezi=$anahtar; path=/; samesite=strict; httponly',
  );
  final baslik = yol == '/Account/Login' ? 'Giriş Yap' : 'Kayıt Ol';
  await _html(
    yanit,
    200,
    '<form action="$yol" method="post">'
    '<h1>$baslik</h1>'
    '<input name="__RequestVerificationToken" type="hidden" value="$anahtar" />'
    '</form>',
  );
}

Future<void> _formGonderimi(
  HttpRequest istek,
  HttpResponse yanit,
  String yol,
) async {
  final govde = await utf8.decoder.bind(istek).join();
  final alanlar = Uri.splitQueryString(govde);

  // Antiforgery: formdaki anahtar, cerezdeki anahtarla ayni olmali.
  final formAnahtari = alanlar['__RequestVerificationToken'];
  final cerezAnahtari = _cerez(istek, antiforgeryCerezi);
  if (formAnahtari == null ||
      formAnahtari != cerezAnahtari ||
      !antiforgeryAnahtarlari.contains(formAnahtari)) {
    print('  Antiforgery doğrulaması başarısız');
    await _metin(yanit, 400, 'Bad Request');
    return;
  }

  final eposta = (alanlar['Email'] ?? '').trim().toLowerCase();
  final sifre = alanlar['Password'] ?? '';

  if (yol == '/Account/Login') {
    if (kullanicilar[eposta] != sifre || sifre.isEmpty) {
      print('  Giriş başarısız: $eposta');
      await _html(yanit, 200, '<p>E-posta veya şifre hatalı.</p>');
      return;
    }
    final oturum = _yeniAnahtar();
    oturumlar[oturum] = eposta;
    print('  Giriş başarılı: $eposta');
    yanit.headers.add('set-cookie', '$oturumCerezi=$oturum; path=/; httponly');
    await _yonlendir(yanit, '/');
    return;
  }

  // Kayit
  final ad = (alanlar['DisplayName'] ?? '').trim();
  final tekrar = alanlar['ConfirmPassword'] ?? '';
  final gecerli =
      ad.length >= 2 &&
      eposta.contains('@') &&
      sifre.length >= 8 &&
      sifre == tekrar &&
      !kullanicilar.containsKey(eposta);
  if (!gecerli) {
    print('  Kayıt başarısız: $eposta');
    await _html(yanit, 200, '<p>Kayıt formunda hata var.</p>');
    return;
  }
  kullanicilar[eposta] = sifre;
  print('  Kayıt başarılı: $eposta');
  await _yonlendir(yanit, '/Account/Login');
}

// KIYAFET API

Future<void> _kiyafetIstegi(
  HttpRequest istek,
  HttpResponse yanit,
  String yol,
  String mod,
) async {
  final eposta = oturumlar[_cerez(istek, oturumCerezi)];
  if (eposta == null) {
    final ajax = istek.headers.value('x-requested-with') == 'XMLHttpRequest';
    print('  Oturum yok -> ${ajax ? 401 : 302}');
    if (ajax) {
      yanit.statusCode = 401;
      await yanit.close();
    } else {
      await _yonlendir(yanit, '/Account/Login?ReturnUrl=${Uri.encodeComponent(yol)}');
    }
    return;
  }

  if (istek.method != 'GET') {
    await _json(yanit, 405, {'hata': 'Sahte sunucu yalnızca GET destekler.'});
    return;
  }
  if (mod == 'yavas') {
    await Future<void>.delayed(const Duration(seconds: 12));
  }
  if (mod == 'hata') {
    await _json(yanit, 500, {'hata': 'Sahte sunucu hatası'});
    return;
  }
  if (mod == 'bozuk') {
    yanit.statusCode = 200;
    yanit.headers.contentType = ContentType.json;
    yanit.write('{"bu": "geçersiz json"');
    await yanit.close();
    return;
  }

  // Demo kullanici ornek kiyafetleri, yeni kullanici bos gardirop gorur.
  final kiyafetler = mod == 'bos' || eposta != demoEposta
      ? const <Map<String, Object?>>[]
      : demoKiyafetleri;

  final parcalar = yol.split('/').where((p) => p.isNotEmpty).toList();
  if (parcalar.length == 2) {
    await _json(yanit, 200, kiyafetler);
  } else if (parcalar.length == 3) {
    final id = int.tryParse(parcalar[2]);
    final bulunan = kiyafetler.where((k) => k['id'] == id).toList();
    if (bulunan.isEmpty) {
      await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'});
    } else {
      await _json(yanit, 200, bulunan.first);
    }
  } else {
    await _json(yanit, 404, {'hata': 'Adres bulunamadı.'});
  }
}

// YARDIMCILAR

String _yeniAnahtar() =>
    base64Url.encode(List<int>.generate(24, (_) => _rastgele.nextInt(256)));

String? _cerez(HttpRequest istek, String ad) {
  for (final cerez in istek.cookies) {
    if (cerez.name == ad) {
      return cerez.value;
    }
  }
  return null;
}

Future<void> _yonlendir(HttpResponse yanit, String hedef) async {
  yanit.statusCode = 302;
  yanit.headers.set('location', hedef);
  await yanit.close();
}

Future<void> _json(HttpResponse yanit, int kod, Object veri) async {
  yanit.statusCode = kod;
  yanit.headers.contentType = ContentType.json; // application/json; utf-8
  yanit.write(jsonEncode(veri));
  await yanit.close();
}

Future<void> _html(HttpResponse yanit, int kod, String govde) async {
  yanit.statusCode = kod;
  yanit.headers.contentType = ContentType.html;
  yanit.write('<!DOCTYPE html><html><body>$govde</body></html>');
  await yanit.close();
}

Future<void> _metin(HttpResponse yanit, int kod, String govde) async {
  yanit.statusCode = kod;
  yanit.headers.contentType = ContentType.text;
  yanit.write(govde);
  await yanit.close();
}
