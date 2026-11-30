// ignore_for_file: avoid_print
//
// SAHTE (MOCK) WEB API SUNUCUSU (4.-6. hafta)
//
// Gercek ASP.NET Core projesi (.NET 10) calistirilamadiginda mobil
// uygulamayi denemek icin kullanilir. Gercek backend'in davranisini taklit
// eder:
//   - POST /api/account/login    : JSON giris; 200 + hesap + Identity cerezi,
//     401 hatali bilgi, 5 hatali denemede 423 (5 dk kilit)
//   - POST /api/account/register : JSON kayit; 201, 400 alan hatalari
//   - POST /api/account/logout   : sunucuda oturumu kapatir (204)
//   - /api/... oturum ister; oturum yoksa 401
//   - GET  /api/clothingitems/antiforgery-token : {"requestToken": "..."}
//   - GET/POST /api/clothingitems, GET/PUT/DELETE /api/clothingitems/{id}
//     (normal kullanici kendi kayitlarini, Admin tum kayitlari gorur)
//   - POST /api/clothingitems/{id}/image : multipart fotograf yukleme
//   - GET  /api/account/me : hesap bilgisi ve roller
//   - GET  /api/categories : kategoriler (+ itemCount)
//   - POST/PUT/DELETE /api/categories : yalnizca Admin (digerleri 403);
//     kiyafeti olan kategori silinemez (409)
//   - GET  /uploads/... : yuklenen fotograflar
//   - Yazma istekleri "RequestVerificationToken" basligi ister; gecersiz
//     veride ProblemDetails (400) doner. Yerel fotograf adresi yalnizca
//     kiyafet sahibinin klasorundeki mevcut bir dosyayi gosterebilir.
//   - Veriler bellekte tutulur; sunucu kapaninca sifirlanir.
//
// Calistirma (mobile klasorunde):
//   dart run tool/mock_api_sunucu.dart            -> normal
//   dart run tool/mock_api_sunucu.dart bos        -> demo gardirobu bos
//   dart run tool/mock_api_sunucu.dart bozuk      -> listede gecersiz JSON
//   dart run tool/mock_api_sunucu.dart hata       -> HTTP 500
//   dart run tool/mock_api_sunucu.dart yavas      -> 12 sn gecikme (zaman asimi)
//   dart run tool/mock_api_sunucu.dart kategorisiz -> sunucuda kategori yok
// Hesaplar:
//   demo@dijitalgardirop.com  / Demo1234!  (Kullanici)
//   admin@dijitalgardirop.com / Admin1234  (Yonetici)
// Durdurmak icin: Ctrl+C

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

const int port = 5038;
const String oturumCerezi = 'DigitalGardrop.Identity';
const String demoEposta = 'demo@dijitalgardirop.com';
const String demoSifre = 'Demo1234!';
const String adminEposta = 'admin@dijitalgardirop.com';
const String adminSifre = 'Admin1234';

class Kullanici {
  Kullanici(this.id, this.ad, this.eposta, this.sifre, {this.admin = false});
  final int id;
  final String ad;
  final String eposta;
  final String sifre;
  final bool admin;
}

/// e-posta -> kullanici
final Map<String, Kullanici> kullanicilar = {
  demoEposta: Kullanici(1, 'Demo Kullanıcı', demoEposta, demoSifre),
  adminEposta: Kullanici(2, 'Yönetici', adminEposta, adminSifre, admin: true),
};
int sonrakiKullaniciId = 3;

/// oturum anahtari -> e-posta
final Map<String, String> oturumlar = {};

/// Hesap kilitleme (Identity: 5 hatali deneme -> 5 dakika).
final Map<String, int> hataliGirisler = {};
final Map<String, DateTime> kilitler = {};

/// API antiforgery anahtari -> oturum anahtari
final Map<String, String> apiAnahtarlari = {};

final Map<int, String> kategoriler = {
  1: 'Üst Giyim',
  2: 'Alt Giyim',
  3: 'Ayakkabı',
  4: 'Dış Giyim',
  5: 'Aksesuar',
};
int sonrakiKategoriId = 6;

const Set<String> mevsimler = {'İlkbahar', 'Yaz', 'Sonbahar', 'Kış', 'Dört Mevsim'};
const Set<String> stiller = {'Günlük', 'Spor', 'Klasik', 'Resmi'};

/// Tum kiyafetler (gercek backend gibi tek tablo; userId sahibi belirtir).
final List<Map<String, Object?>> kiyafetler = [];
int sonrakiKiyafetId = 100;

/// Yuklenen fotograflar: "/uploads/..." -> dosya
final Map<String, Uint8List> fotograflar = {};

final Random _rastgele = Random.secure();

void _ornekVerileriYukle(String mod) {
  if (mod == 'bos') return;
  kiyafetler.addAll([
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
    {'id': 12, 'name': 'Gümüş Kolye (eksik alanlı kayıt)', 'categoryId': 5, 'userId': 1},
    // Bozuk kayit (id yok): uygulama bu kaydi atlamali.
    {'name': 'Kimliksiz bozuk kayıt', 'color': 'Mor', 'userId': 1},
    // Yoneticinin icerik yonetiminde gorecegi baska kullanici kaydi.
    {
      'id': 20,
      'name': 'Başka Kullanıcının Ceketi',
      'category': 'Dış Giyim',
      'categoryId': 4,
      'color': 'Kahverengi',
      'season': 'Kış',
      'style': 'Klasik',
      'imageUrl': null,
      'userId': 2,
    },
  ]);
}

Future<void> main(List<String> argumanlar) async {
  final mod = argumanlar.isEmpty ? 'normal' : argumanlar.first;
  const gecerliModlar = {
    'normal',
    'bos',
    'bozuk',
    'hata',
    'yavas',
    'kategorisiz',
  };

  if (!gecerliModlar.contains(mod)) {
    print('Bilinmeyen mod: $mod. Seçenekler: ${gecerliModlar.join(', ')}');
    exitCode = 64;
    return;
  }
  _ornekVerileriYukle(mod);
  if (mod == 'kategorisiz') {
    kategoriler.clear();
  }

  // anyIPv4: hem iOS Simulator (localhost) hem Android emulatoru
  // (10.0.2.2) bu sunucuya ulasabilir.
  final sunucu = await HttpServer.bind(InternetAddress.anyIPv4, port);
  print('Sahte API çalışıyor: http://localhost:$port  (mod: $mod)');
  print('Kullanıcı: $demoEposta / $demoSifre');
  print('Yönetici:  $adminEposta / $adminSifre');
  print('Durdurmak için Ctrl+C');

  // Her istek ayri islenir; yavas modda diger istekler beklemez.
  sunucu.listen((istek) => _istegiIsle(istek, mod));
}

Future<void> _istegiIsle(HttpRequest istek, String mod) async {
  final yol = istek.uri.path;
  print('${DateTime.now().toIso8601String()}  ${istek.method} $yol');
  final yanit = istek.response;

  try {
    // Oturum gerektirmeyen JSON hesap uc noktalari.
    if (istek.method == 'POST' &&
        (yol == '/api/account/login' || yol == '/api/account/register')) {
      if (istek.headers.contentType?.mimeType != 'application/json') {
        await _json(yanit, 415, {'title': 'Unsupported Media Type'});
      } else if (yol == '/api/account/login') {
        await _jsonGiris(istek, yanit);
      } else {
        await _jsonKayit(istek, yanit);
      }
      return;
    }

    if (yol.startsWith('/uploads/') && istek.method == 'GET') {
      final dosya = fotograflar[yol];
      if (dosya == null) {
        await _metin(yanit, 404, 'Bulunamadı');
      } else {
        yanit.headers.contentType = ContentType('image', _uzanti(yol));
        yanit.add(dosya);
        await yanit.close();
      }
      return;
    }

    if (yol.startsWith('/api/')) {
      await _apiIstegi(istek, yanit, yol, mod);
      return;
    }

    await _json(yanit, 404, {'hata': 'Adres bulunamadı.'});
  } catch (hata) {
    print('  Sunucu hatası: $hata');
    await _json(yanit, 500, {'hata': 'Sahte sunucu hatası'});
  }
}

// GIRIS / KAYIT (JSON) - web AccountApiController ile ayni kurallar

Map<String, Object?> _hesapJson(Kullanici k) => {
  'id': k.id,
  'displayName': k.ad,
  'email': k.eposta,
  'profileImageUrl': null,
  'roles': [k.admin ? 'Admin' : 'User'],
  'isAdmin': k.admin,
};

Future<Map<dynamic, dynamic>> _jsonGovde(HttpRequest istek) async {
  try {
    final govde = jsonDecode(await utf8.decoder.bind(istek).join());
    return govde is Map ? govde : {};
  } on FormatException {
    return {};
  }
}

Future<void> _dogrulamaHatasi(
  HttpResponse yanit,
  Map<String, List<String>> hatalar,
) => _json(yanit, 400, {
  'title': 'One or more validation errors occurred.',
  'status': 400,
  'errors': hatalar,
});

Future<void> _jsonGiris(HttpRequest istek, HttpResponse yanit) async {
  final veri = await _jsonGovde(istek);
  final eposta = (veri['email'] is String ? veri['email'] as String : '')
      .trim()
      .toLowerCase();
  final sifre = veri['password'] is String ? veri['password'] as String : '';

  final hatalar = <String, List<String>>{
    if (eposta.isEmpty) 'Email': ['E-posta zorunludur.'],
    if (eposta.isNotEmpty && !eposta.contains('@'))
      'Email': ['Geçerli bir e-posta giriniz.'],
    if (sifre.isEmpty) 'Password': ['Şifre zorunludur.'],
  };
  if (hatalar.isNotEmpty) {
    await _dogrulamaHatasi(yanit, hatalar);
    return;
  }

  final kullanici = kullanicilar[eposta];
  if (kullanici == null) {
    await _json(yanit, 401, {'title': 'E-posta veya şifre hatalı.', 'status': 401});
    return;
  }

  final kilit = kilitler[eposta];
  if (kilit != null && kilit.isAfter(DateTime.now())) {
    await _kilitli(yanit);
    return;
  }

  if (kullanici.sifre != sifre) {
    final sayi = (hataliGirisler[eposta] ?? 0) + 1;
    hataliGirisler[eposta] = sayi;
    print('  Giriş başarısız ($sayi): $eposta');
    if (sayi >= 5) {
      hataliGirisler.remove(eposta);
      kilitler[eposta] = DateTime.now().add(const Duration(minutes: 5));
      await _kilitli(yanit);
      return;
    }
    await _json(yanit, 401, {'title': 'E-posta veya şifre hatalı.', 'status': 401});
    return;
  }

  hataliGirisler.remove(eposta);
  final oturum = _yeniAnahtar();
  oturumlar[oturum] = eposta;
  print('  Giriş başarılı: $eposta${kullanici.admin ? ' (Admin)' : ''}');
  yanit.headers.add(
    'set-cookie',
    '$oturumCerezi=$oturum; path=/; samesite=lax; httponly',
  );
  await _json(yanit, 200, _hesapJson(kullanici));
}

Future<void> _kilitli(HttpResponse yanit) => _json(yanit, 423, {
  'title': 'Çok fazla hatalı giriş yaptınız. 5 dakika sonra tekrar deneyiniz.',
  'status': 423,
});

Future<void> _jsonKayit(HttpRequest istek, HttpResponse yanit) async {
  final veri = await _jsonGovde(istek);
  String alan(String ad) => veri[ad] is String ? veri[ad] as String : '';
  final ad = alan('displayName').trim();
  final eposta = alan('email').trim().toLowerCase();
  final sifre = alan('password');
  final tekrar = alan('confirmPassword');

  final hatalar = <String, List<String>>{};
  void ekle(String alanAdi, String mesaj) =>
      (hatalar[alanAdi] ??= []).add(mesaj);

  if (ad.isEmpty) {
    ekle('DisplayName', 'Kullanıcı adı zorunludur.');
  } else if (ad.length < 2 || ad.length > 80) {
    ekle('DisplayName', 'Kullanıcı adı 2-80 karakter olmalıdır.');
  }
  if (eposta.isEmpty) {
    ekle('Email', 'E-posta zorunludur.');
  } else if (!eposta.contains('@')) {
    ekle('Email', 'Geçerli bir e-posta giriniz.');
  }
  if (sifre.length < 8) {
    ekle('Password', 'Şifre en az 8 karakter olmalıdır.');
  }
  if (tekrar != sifre) {
    ekle('ConfirmPassword', 'Şifreler eşleşmiyor.');
  }
  if (hatalar.isNotEmpty) {
    await _dogrulamaHatasi(yanit, hatalar);
    return;
  }
  if (kullanicilar.containsKey(eposta)) {
    await _dogrulamaHatasi(yanit, {
      'Email': ['Bu e-posta adresi zaten kayıtlı.'],
    });
    return;
  }
  // Identity parola kurallari: buyuk harf, kucuk harf ve rakam.
  if (!RegExp('[A-Z]').hasMatch(sifre)) {
    ekle('Password', "Passwords must have at least one uppercase ('A'-'Z').");
  }
  if (!RegExp('[a-z]').hasMatch(sifre)) {
    ekle('Password', "Passwords must have at least one lowercase ('a'-'z').");
  }
  if (!RegExp('[0-9]').hasMatch(sifre)) {
    ekle('Password', "Passwords must have at least one digit ('0'-'9').");
  }
  if (hatalar.isNotEmpty) {
    await _dogrulamaHatasi(yanit, hatalar);
    return;
  }

  final yeni = Kullanici(sonrakiKullaniciId++, ad, eposta, sifre);
  kullanicilar[eposta] = yeni;
  print('  Kayıt başarılı: $eposta');
  await _json(yanit, 201, _hesapJson(yeni));
}

// API

Future<void> _apiIstegi(
  HttpRequest istek,
  HttpResponse yanit,
  String yol,
  String mod,
) async {
  final oturum = _cerez(istek, oturumCerezi);
  final kullanici = kullanicilar[oturumlar[oturum]];
  if (oturum == null || kullanici == null) {
    print('  Oturum yok -> 401');
    yanit.statusCode = 401;
    await yanit.close();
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

  if (yol == '/api/account/me' && istek.method == 'GET') {
    await _json(yanit, 200, _hesapJson(kullanici));
    return;
  }

  if (yol == '/api/clothingitems/antiforgery-token' && istek.method == 'GET') {
    final anahtar = _yeniAnahtar();
    apiAnahtarlari[anahtar] = oturum;
    await _json(yanit, 200, {'requestToken': anahtar});
    return;
  }

  // Yazma istekleri antiforgery basligi ister (gercek backend gibi).
  if (istek.method != 'GET') {
    final apiAnahtari = istek.headers.value('RequestVerificationToken');
    if (apiAnahtari == null || apiAnahtarlari[apiAnahtari] != oturum) {
      print('  Antiforgery başlığı geçersiz');
      await _json(yanit, 400, {'title': 'Bad Request', 'status': 400});
      return;
    }
  }

  if (yol == '/api/account/logout' && istek.method == 'POST') {
    oturumlar.remove(oturum);
    apiAnahtarlari.removeWhere((_, sahip) => sahip == oturum);
    print('  Çıkış: ${kullanici.eposta}');
    yanit.headers.add(
      'set-cookie',
      '$oturumCerezi=; expires=Thu, 01 Jan 1970 00:00:00 GMT; path=/',
    );
    yanit.statusCode = 204;
    await yanit.close();
    return;
  }

  if (parcalar.length >= 2 && parcalar[1] == 'categories') {
    await _kategoriIstegi(istek, yanit, parcalar, kullanici);
  } else if (parcalar.length >= 2 && parcalar[1] == 'clothingitems') {
    await _kiyafetIstegi(istek, yanit, parcalar, kullanici, mod);
  } else {
    await _json(yanit, 404, {'hata': 'Adres bulunamadı.'});
  }
}

Future<void> _kategoriIstegi(
  HttpRequest istek,
  HttpResponse yanit,
  List<String> parcalar,
  Kullanici kullanici,
) async {
  final id = parcalar.length == 3 ? int.tryParse(parcalar[2]) : null;

  if (istek.method == 'GET' && parcalar.length == 2) {
    await _json(yanit, 200, [
      for (final giris in kategoriler.entries)
        {
          'id': giris.key,
          'name': giris.value,
          'itemCount': kiyafetler.where((k) => k['categoryId'] == giris.key).length,
        },
    ]);
    return;
  }

  // Ekleme/duzenleme/silme yalnizca Admin (gercek backend: [Authorize(Roles)]).
  if (!kullanici.admin) {
    print('  Yetki yok (Admin değil) -> 403');
    yanit.statusCode = 403;
    await yanit.close();
    return;
  }

  if (istek.method == 'DELETE' && id != null) {
    if (!kategoriler.containsKey(id)) {
      await _json(yanit, 404, {'hata': 'Kategori bulunamadı.'});
    } else if (kiyafetler.any((k) => k['categoryId'] == id)) {
      await _json(yanit, 409, {
        'title': 'Kategori silinemedi.',
        'detail': 'Bu kategoride kıyafet bulunduğu için silinemez.',
        'status': 409,
      });
    } else {
      kategoriler.remove(id);
      print('  Kategori silindi: $id');
      yanit.statusCode = 204;
      await yanit.close();
    }
    return;
  }

  if ((istek.method == 'POST' && parcalar.length == 2) ||
      (istek.method == 'PUT' && id != null)) {
    final govde = jsonDecode(await utf8.decoder.bind(istek).join());
    final ad = govde is Map && govde['name'] is String
        ? (govde['name'] as String).trim()
        : '';
    String? hata;
    if (ad.isEmpty) {
      hata = 'Kategori adı zorunludur.';
    } else if (ad.length < 2 || ad.length > 50) {
      hata = 'Kategori adı 2-50 karakter olmalıdır.';
    } else if (kategoriler.entries.any(
      (g) => g.value.toLowerCase() == ad.toLowerCase() && g.key != id,
    )) {
      hata = 'Bu adda bir kategori zaten var.';
    }
    if (hata != null) {
      await _json(yanit, 400, {
        'title': 'One or more validation errors occurred.',
        'status': 400,
        'errors': {
          'Name': [hata],
        },
      });
      return;
    }
    if (istek.method == 'POST') {
      final yeniId = sonrakiKategoriId++;
      kategoriler[yeniId] = ad;
      print('  Kategori eklendi: $ad');
      await _json(yanit, 201, {'id': yeniId, 'name': ad, 'itemCount': 0});
    } else if (!kategoriler.containsKey(id)) {
      await _json(yanit, 404, {'hata': 'Kategori bulunamadı.'});
    } else {
      kategoriler[id!] = ad;
      for (final k in kiyafetler.where((k) => k['categoryId'] == id)) {
        k['category'] = ad;
      }
      print('  Kategori güncellendi: $id -> $ad');
      yanit.statusCode = 204;
      await yanit.close();
    }
    return;
  }

  await _json(yanit, 405, {'hata': 'Desteklenmeyen istek.'});
}

Future<void> _kiyafetIstegi(
  HttpRequest istek,
  HttpResponse yanit,
  List<String> parcalar,
  Kullanici kullanici,
  String mod,
) async {
  // Normal kullanici kendi kiyafetlerini, Admin tum kiyafetleri gorur.
  final erisilebilir = kiyafetler
      .where((k) => kullanici.admin || k['userId'] == kullanici.id)
      .toList();

  final id = parcalar.length >= 3 ? int.tryParse(parcalar[2]) : null;
  if (parcalar.length >= 3 && id == null) {
    await _json(yanit, 404, {'hata': 'Adres bulunamadı.'});
    return;
  }
  final kayit = id == null ? null : _bul(erisilebilir, id);

  // POST /api/clothingitems/{id}/image
  if (parcalar.length == 4 && parcalar[3] == 'image' && istek.method == 'POST') {
    if (kayit == null) {
      await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'});
      return;
    }
    final dosya = await _multipartDosya(istek, 'file');
    final hata = dosya == null
        ? 'Fotoğraf dosyası seçiniz.'
        : _fotografHatasi(dosya.ad, dosya.baytlar.length);
    if (hata != null) {
      await _json(yanit, 400, {
        'title': 'One or more validation errors occurred.',
        'status': 400,
        'errors': {
          'file': [hata],
        },
      });
      return;
    }
    final sahip = (kayit['userId'] as int?) ?? kullanici.id;
    final adres = '/uploads/clothing/$sahip/${_hexAd()}.${_uzanti(dosya!.ad)}';
    final onceki = kayit['imageUrl'];
    if (onceki is String) fotograflar.remove(onceki);
    fotograflar[adres] = dosya.baytlar;
    kayit['imageUrl'] = adres;
    print('  Fotoğraf yüklendi: $adres (${dosya.baytlar.length} bayt)');
    await _json(yanit, 200, kayit);
    return;
  }

  if (parcalar.length > 3) {
    await _json(yanit, 404, {'hata': 'Adres bulunamadı.'});
    return;
  }

  if (istek.method == 'GET') {
    if (id == null) {
      if (mod == 'bozuk') {
        yanit.statusCode = 200;
        yanit.headers.contentType = ContentType.json;
        yanit.write('{"bu": "geçersiz json"');
        await yanit.close();
      } else {
        await _json(yanit, 200, erisilebilir);
      }
    } else {
      kayit == null
          ? await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'})
          : await _json(yanit, 200, kayit);
    }
    return;
  }

  if (istek.method == 'DELETE' && id != null) {
    if (kayit == null) {
      await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'});
      return;
    }
    kiyafetler.remove(kayit);
    print('  Silindi: $id');
    yanit.statusCode = 204;
    await yanit.close();
    return;
  }

  if ((istek.method == 'POST' && id == null) ||
      (istek.method == 'PUT' && id != null)) {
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
    if (istek.method == 'PUT' && kayit == null) {
      await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'});
      return;
    }
    // Gercek backend: yerel fotograf adresi kiyafet sahibine ait olmali.
    final sahipId = istek.method == 'POST'
        ? kullanici.id
        : (kayit!['userId'] as int?) ?? kullanici.id;
    if (!_gorselSahibinMi(veri['imageUrl'], sahipId, kayit?['imageUrl'])) {
      print('  Görsel sahiplik hatası');
      await _dogrulamaHatasi(yanit, {
        'ImageUrl': [
          'Bu görsel adresi kullanılamaz. Fotoğrafı uygulamadan yükleyiniz.',
        ],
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
      final yeni = {'id': sonrakiKiyafetId++, ...alanlar, 'userId': kullanici.id};
      kiyafetler.add(yeni);
      print('  Eklendi: ${yeni['id']}');
      yanit.headers.set('location', '/api/clothingitems/${yeni['id']}');
      await _json(yanit, 201, yeni);
    } else if (kayit == null) {
      await _json(yanit, 404, {'hata': 'Kıyafet bulunamadı.'});
    } else {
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
  // Gercek backend'deki [ClothingImageUrl] kurali.
  final gorsel = veri['imageUrl'];
  if (gorsel is String && gorsel.isNotEmpty && !_gorselGecerli(gorsel)) {
    hatalar['ImageUrl'] = ['Geçerli bir görsel adresi giriniz.'];
  }
  return hatalar;
}

/// Web ClothingItemsApiController.IsImageUrlAllowed ile ayni kural.
bool _gorselSahibinMi(Object? adres, int sahipId, Object? mevcut) {
  if (adres is! String || adres.isEmpty || !adres.startsWith('/')) {
    return true;
  }
  if (adres == mevcut) return true;
  return adres.startsWith('/uploads/clothing/$sahipId/') &&
      fotograflar.containsKey(adres);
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

/// Web'deki LocalImageStorage kurallari: JPG/PNG/WEBP, en fazla 5 MB.
String? _fotografHatasi(String ad, int boyut) {
  if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(_uzanti(ad))) {
    return 'Yalnızca JPG, PNG ve WEBP fotoğrafları yükleyebilirsiniz.';
  }
  if (boyut <= 0 || boyut > 5 * 1024 * 1024) {
    return "Fotoğraf 5 MB'den küçük ve boş olmayan bir dosya olmalıdır.";
  }
  return null;
}

/// Basit multipart/form-data ayristirici: [alan] adli dosyayi dondurur.
Future<({String ad, Uint8List baytlar})?> _multipartDosya(
  HttpRequest istek,
  String alan,
) async {
  final sinir = istek.headers.contentType?.parameters['boundary'];
  if (sinir == null) return null;
  final govde = BytesBuilder(copy: false);
  await for (final parca in istek) {
    govde.add(parca);
  }
  final veri = govde.takeBytes();
  final ayrac = utf8.encode('--$sinir');

  var konum = _bulBayt(veri, ayrac, 0);
  while (konum >= 0) {
    final baslikBasi = konum + ayrac.length + 2; // \r\n
    final baslikSonu = _bulBayt(veri, utf8.encode('\r\n\r\n'), baslikBasi);
    if (baslikSonu < 0) return null;
    final basliklar = utf8.decode(
      veri.sublist(baslikBasi, baslikSonu),
      allowMalformed: true,
    );
    final sonraki = _bulBayt(veri, ayrac, baslikSonu + 4);
    if (sonraki < 0) return null;
    final ad = RegExp('name="([^"]*)"').firstMatch(basliklar)?.group(1);
    final dosyaAdi = RegExp('filename="([^"]*)"').firstMatch(basliklar)?.group(1);
    if (ad == alan && dosyaAdi != null) {
      // Icerik, sonraki ayractan onceki \r\n'e kadardir.
      return (
        ad: dosyaAdi,
        baytlar: Uint8List.fromList(veri.sublist(baslikSonu + 4, sonraki - 2)),
      );
    }
    konum = sonraki;
  }
  return null;
}

int _bulBayt(List<int> veri, List<int> aranan, int baslangic) {
  for (var i = baslangic; i <= veri.length - aranan.length; i++) {
    var esit = true;
    for (var j = 0; j < aranan.length; j++) {
      if (veri[i + j] != aranan[j]) {
        esit = false;
        break;
      }
    }
    if (esit) return i;
  }
  return -1;
}

// YARDIMCILAR

String _uzanti(String ad) {
  final nokta = ad.lastIndexOf('.');
  return nokta < 0 ? '' : ad.substring(nokta + 1).toLowerCase();
}

String _hexAd() => List.generate(
  16,
  (_) => _rastgele.nextInt(256).toRadixString(16).padLeft(2, '0'),
).join();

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

Future<void> _json(HttpResponse yanit, int kod, Object veri) async {
  yanit.statusCode = kod;
  yanit.headers.contentType = ContentType.json; // application/json; utf-8
  yanit.write(jsonEncode(veri));
  await yanit.close();
}

Future<void> _metin(HttpResponse yanit, int kod, String govde) async {
  yanit.statusCode = kod;
  yanit.headers.contentType = ContentType.text;
  yanit.write(govde);
  await yanit.close();
}
