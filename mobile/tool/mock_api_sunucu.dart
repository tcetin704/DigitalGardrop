// ignore_for_file: avoid_print
//
// 4. HAFTA: SAHTE (MOCK) WEB API SUNUCUSU
//
// Gercek ASP.NET Core projesi (.NET 10) calistirilamadiginda mobil
// uygulamayi denemek icin kullanilir. Gercek backend'in davranisini taklit
// eder:
//   - GET  /Account/Login, /Account/Register : gizli antiforgery alanli form
//   - POST /Account/Login    : basariliysa 302 + "DigitalGardrop.Identity" cerezi
//   - POST /Account/Register : basariliysa 302 (giris sayfasina)
//   - GET  /api/clothingitems, /api/clothingitems/{id} : oturum ister;
//     oturum yoksa X-Requested-With basliginda 401, yoksa 302 doner.
//   - GET  /api/clothingitems/antiforgery-token : {"requestToken": "..."}
//   - POST/PUT/DELETE /api/clothingitems : "RequestVerificationToken"
//     basligi ister; gecersiz veride ProblemDetails (400) doner.
//   - Veriler bellekte tutulur; sunucu kapaninca sifirlanir.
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
const String oturumCerezi = 'DigitalGardrop.Identity';
const String antiforgeryCerezi = '.AspNetCore.Antiforgery.Mock';
const String demoEposta = 'demo@dijitalgardirop.com';
const String demoSifre = 'Demo1234!';

/// e-posta -> sifre
final Map<String, String> kullanicilar = {demoEposta: demoSifre};

/// oturum anahtari -> e-posta
final Map<String, String> oturumlar = {};

/// Gecerli antiforgery anahtarlari.
final Set<String> antiforgeryAnahtarlari = {};

/// API icin verilen antiforgery anahtari -> oturum anahtari.
final Map<String, String> apiAnahtarlari = {};

/// e-posta -> kullanicinin kiyafetleri (ilk istekte olusturulur).
final Map<String, List<Map<String, Object?>>> gardiroplar = {};

int sonrakiId = 100;

const Map<int, String> kategoriler = {
  1: 'Üst Giyim',
  2: 'Alt Giyim',
  3: 'Ayakkabı',
  4: 'Dış Giyim',
  5: 'Aksesuar',
};
const Set<String> mevsimler = {'İlkbahar', 'Yaz', 'Sonbahar', 'Kış', 'Dört Mevsim'};
const Set<String> stiller = {'Günlük', 'Spor', 'Klasik', 'Resmi'};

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
    // Web formundan yuklenmis fotograf gibi goreli adres.
    'imageUrl': '/uploads/clothing/1/0123456789abcdef0123456789abcdef.jpg',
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
  final oturum = _cerez(istek, oturumCerezi);
  final eposta = oturumlar[oturum];
  if (oturum == null || eposta == null) {
    final ajax = istek.headers.value('x-requested-with') == 'XMLHttpRequest';
    print('  Oturum yok -> ${ajax ? 401 : 302}');
    if (ajax) {
      yanit.statusCode = 401;
      await yanit.close();
    } else {
      await _yonlendir(
        yanit,
        '/Account/Login?ReturnUrl=${Uri.encodeComponent(yol)}',
      );
    }
    return;
  }

  if (mod == 'yavas') {
    await Future<void>.delayed(const Duration(seconds: 12));
  }
  if (mod == 'hata') {
    await _json(yanit, 500, {'hata': 'Sahte sunucu hatası'});
    return;
  }

  final parcalar = yol.split('/').where((p) => p.isNotEmpty).toList();

  // GET /api/clothingitems/antiforgery-token
  if (parcalar.length == 3 && parcalar[2] == 'antiforgery-token') {
    final anahtar = _yeniAnahtar();
    apiAnahtarlari[anahtar] = oturum;
    await _json(yanit, 200, {'requestToken': anahtar});
    return;
  }

  if (mod == 'bozuk' && istek.method == 'GET') {
    yanit.statusCode = 200;
    yanit.headers.contentType = ContentType.json;
    yanit.write('{"bu": "geçersiz json"');
    await yanit.close();
    return;
  }

  // Demo kullanici ornek kiyafetlerle, yeni kullanici bos gardiropla baslar.
  final gardirop = gardiroplar.putIfAbsent(
    eposta,
    () => mod != 'bos' && eposta == demoEposta
        ? [for (final k in demoKiyafetleri) Map<String, Object?>.of(k)]
        : <Map<String, Object?>>[],
  );

  final id = parcalar.length == 3 ? int.tryParse(parcalar[2]) : null;
  if (parcalar.length > 3 || (parcalar.length == 3 && id == null)) {
    await _json(yanit, 404, {'hata': 'Adres bulunamadı.'});
    return;
  }

  if (istek.method == 'GET') {
    if (id == null) {
      await _json(yanit, 200, gardirop);
    } else {
      final kayit = _bul(gardirop, id);
      kayit == null
          ? await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'})
          : await _json(yanit, 200, kayit);
    }
    return;
  }

  // Yazma istekleri antiforgery basligi ister (gercek backend gibi).
  final apiAnahtari = istek.headers.value('RequestVerificationToken');
  if (apiAnahtari == null || apiAnahtarlari[apiAnahtari] != oturum) {
    print('  Antiforgery başlığı geçersiz');
    await _json(yanit, 400, {'title': 'Bad Request', 'status': 400});
    return;
  }

  if (istek.method == 'DELETE' && id != null) {
    final kayit = _bul(gardirop, id);
    if (kayit == null) {
      await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'});
      return;
    }
    gardirop.remove(kayit);
    print('  Silindi: $id');
    yanit.statusCode = 204;
    await yanit.close();
    return;
  }

  if (istek.method == 'POST' && id == null ||
      istek.method == 'PUT' && id != null) {
    final govde = jsonDecode(await utf8.decoder.bind(istek).join());
    final veri = govde is Map ? govde : <String, Object?>{};
    final hatalar = _dogrula(veri);
    if (hatalar.isNotEmpty) {
      print('  Doğrulama hatası: ${hatalar.keys.join(', ')}');
      await _json(yanit, 400, {
        'title': 'One or more validation errors occurred.',
        'status': 400,
        'errors': hatalar,
      });
      return;
    }
    final kategoriId = (veri['categoryId'] as num).toInt();
    final alanlar = <String, Object?>{
      'name': (veri['name'] as String).trim(),
      'category': kategoriler[kategoriId],
      'categoryId': kategoriId,
      'color': (veri['color'] as String).trim(),
      'season': veri['season'],
      'style': veri['style'],
      'imageUrl': veri['imageUrl'],
    };

    if (istek.method == 'POST') {
      final yeni = {'id': sonrakiId++, ...alanlar, 'userId': 1};
      gardirop.add(yeni);
      print('  Eklendi: ${yeni['id']}');
      yanit.headers.set('location', '/api/clothingitems/${yeni['id']}');
      await _json(yanit, 201, yeni);
    } else {
      final kayit = _bul(gardirop, id!);
      if (kayit == null) {
        await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'});
        return;
      }
      kayit.addAll(alanlar);
      print('  Güncellendi: $id');
      yanit.statusCode = 204;
      await yanit.close();
    }
    return;
  }

  await _json(yanit, 405, {'hata': 'Desteklenmeyen istek.'});
}

Map<String, Object?>? _bul(List<Map<String, Object?>> liste, int id) {
  for (final kayit in liste) {
    if (kayit['id'] == id) {
      return kayit;
    }
  }
  return null;
}

/// Web projesindeki ClothingItemApiRequest kurallari.
Map<String, List<String>> _dogrula(Map<dynamic, dynamic> veri) {
  final hatalar = <String, List<String>>{};
  final ad = veri['name'];
  if (ad is! String || ad.trim().isEmpty) {
    hatalar['Name'] = ['Kıyafet adı zorunludur.'];
  } else if (ad.trim().length < 3 || ad.trim().length > 80) {
    hatalar['Name'] = ['Kıyafet adı 3-80 karakter olmalıdır.'];
  }
  final kategori = veri['categoryId'];
  if (kategori is! num) {
    hatalar['CategoryId'] = ['Kategori seçiniz.'];
  } else if (!kategoriler.containsKey(kategori.toInt())) {
    hatalar['CategoryId'] = ['Geçerli bir kategori seçiniz.'];
  }
  final renk = veri['color'];
  if (renk is! String || renk.trim().isEmpty) {
    hatalar['Color'] = ['Renk zorunludur.'];
  } else if (renk.trim().length > 30) {
    hatalar['Color'] = ['Renk en fazla 30 karakter olabilir.'];
  }
  if (!mevsimler.contains(veri['season'])) {
    hatalar['Season'] = ['Mevsim zorunludur.'];
  }
  if (!stiller.contains(veri['style'])) {
    hatalar['Style'] = ['Stil zorunludur.'];
  }
  // Gercek backend'deki [ClothingImageUrl] kurali: sunucunun kendi
  // /uploads/clothing/{kullanici}/{dosya}.{jpg|jpeg|png|webp} adresi veya
  // harici http/https adresi kabul edilir.
  final gorsel = veri['imageUrl'];
  if (gorsel is String && gorsel.isNotEmpty && !_gorselGecerli(gorsel)) {
    hatalar['ImageUrl'] = ['Geçerli bir görsel adresi giriniz.'];
  }
  return hatalar;
}

bool _gorselGecerli(String adres) {
  if (adres.startsWith('/')) {
    return RegExp(
      r'^/uploads/clothing/[1-9][0-9]*/[a-zA-Z0-9_-]+\.(jpg|jpeg|png|webp)$',
      caseSensitive: false,
    ).hasMatch(adres);
  }
  final uri = Uri.tryParse(adres);
  return uri != null &&
      (uri.scheme == 'http' || uri.scheme == 'https') &&
      uri.host.isNotEmpty;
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
