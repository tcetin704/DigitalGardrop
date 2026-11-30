import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'api_ayarlari.dart';
import 'api_exception.dart';
import 'form_yardimcilari.dart';

/// 4. HAFTA: Web API ile konuşan düşük seviyeli istemci.
///
/// Sorumlulukları ayrı adımlara bölünmüştür:
///   1) Adresi oluştur  2) İsteği zaman aşımıyla gönder
///   3) Durum kodunu kontrol et  4) JSON'u çöz
/// Her adımdaki hata [ApiException]'a çevrilir.
///
/// Web projesi oturumu çerezle tuttuğu için istemci sunucudan gelen
/// çerezleri saklar ve sonraki isteklere ekler.
class ApiClient {
  ApiClient({http.Client? client, String? tabanAdres, Duration? zamanAsimi})
    : _client = client ?? http.Client(),
      tabanAdres = tabanAdres ?? ApiAyarlari.tabanAdres,
      _zamanAsimi = zamanAsimi ?? ApiAyarlari.zamanAsimi;

  /// Web projesindeki Program.cs'de tanımlı oturum çerezinin adı.
  static const String oturumCerezAdi = 'DigitalGardrop.Auth';

  final http.Client _client;
  final String tabanAdres;
  final Duration _zamanAsimi;

  /// Çerez adı -> değeri.
  final Map<String, String> _cerezler = {};

  /// Sunucudan oturum çerezi alınmış mı?
  bool get oturumVar => _cerezler.containsKey(oturumCerezAdi);

  /// Saklanan tüm çerezleri siler (çıkış yap).
  void oturumuKapat() => _cerezler.clear();

  /// GET isteği gönderir ve çözülmüş JSON değerini döndürür.
  Future<Object?> getJson(String yol) async {
    final adres = _adresOlustur(yol);
    final yanit = await _gonder(
      'GET',
      adres,
      basliklar: const {
        'Accept': 'application/json',
        // ASP.NET Core cerez dogrulamasi bu baslik varsa giris sayfasina
        // yonlendirmek yerine dogrudan 401 dondurur.
        'X-Requested-With': 'XMLHttpRequest',
      },
    );
    _durumKodunuKontrolEt(yanit, adres);
    return _jsonCoz(yanit, adres);
  }

  /// HTML sayfası (giriş/kayıt formu) getirir.
  Future<String> getHtml(String yol) async {
    final adres = _adresOlustur(yol);
    final yanit = await _gonder(
      'GET',
      adres,
      basliklar: const {'Accept': 'text/html'},
    );
    _durumKodunuKontrolEt(yanit, adres);
    return _govdeyiOku(yanit);
  }

  /// Form gönderir. Yönlendirmeler takip edilmez; yanıt olduğu gibi döner
  /// (başarılı girişte sunucu 302 ile yönlendirir).
  Future<http.Response> postForm(String yol, Map<String, String> alanlar) {
    return _gonder(
      'POST',
      _adresOlustur(yol),
      basliklar: const {'Accept': 'text/html'},
      form: alanlar,
    );
  }

  /// Sunucunun verdiği göreli görsel adresini ("/uploads/...") tam adrese
  /// çevirir. Boşsa null döner.
  String? gorselAdresiniCoz(String? adres) {
    if (adres == null || adres.trim().isEmpty) {
      return null;
    }
    final uri = Uri.tryParse(adres.trim());
    if (uri == null) {
      return null;
    }
    if (uri.hasScheme) {
      return uri.toString();
    }
    return Uri.parse(_temizTaban).resolveUri(uri).toString();
  }

  String get _temizTaban => tabanAdres.endsWith('/')
      ? tabanAdres.substring(0, tabanAdres.length - 1)
      : tabanAdres;

  Uri _adresOlustur(String yol) => Uri.parse('$_temizTaban$yol');

  Future<http.Response> _gonder(
    String metot,
    Uri adres, {
    Map<String, String> basliklar = const {},
    Map<String, String>? form,
  }) async {
    final istek = http.Request(metot, adres)
      ..followRedirects = false
      ..headers.addAll(basliklar);
    if (_cerezler.isNotEmpty) {
      istek.headers['Cookie'] = _cerezBasligi();
    }
    if (form != null) {
      istek.bodyFields = form;
    }

    try {
      final akis = await _client.send(istek).timeout(_zamanAsimi);
      final yanit = await http.Response.fromStream(akis).timeout(_zamanAsimi);
      _cerezleriKaydet(yanit);
      return yanit;
    } on TimeoutException {
      throw ApiException(ApiHataTuru.zamanAsimi, ayrinti: adres.toString());
    } on http.ClientException catch (hata) {
      // Sunucu kapali, adres yanlis veya ag yok.
      throw ApiException(
        ApiHataTuru.baglanti,
        ayrinti: '$adres - ${hata.message}',
      );
    }
  }

  void _cerezleriKaydet(http.BaseResponse yanit) {
    final baslik = yanit.headers['set-cookie'];
    if (baslik == null || baslik.isEmpty) {
      return;
    }
    for (final setCookie in setCookieBasliklariniAyir(baslik)) {
      final cerez = cerezAyristir(setCookie);
      if (cerez == null) {
        continue;
      }
      if (cerezSilinsinMi(setCookie)) {
        _cerezler.remove(cerez.key);
      } else {
        _cerezler[cerez.key] = cerez.value;
      }
    }
  }

  String _cerezBasligi() =>
      _cerezler.entries.map((e) => '${e.key}=${e.value}').join('; ');

  void _durumKodunuKontrolEt(http.Response yanit, Uri adres) {
    final kod = yanit.statusCode;
    final ayrinti = adres.toString();

    if (kod >= 200 && kod < 300) {
      return;
    } else if (kod >= 300 && kod < 400) {
      // Oturum yoksa sunucu giris sayfasina yonlendirebilir.
      final hedef = yanit.headers['location'] ?? '';
      throw ApiException(
        hedef.contains('/Account/Login')
            ? ApiHataTuru.yetkisiz
            : ApiHataTuru.sunucu,
        durumKodu: kod,
        ayrinti: '$ayrinti -> $hedef',
      );
    } else if (kod == 401 || kod == 403) {
      throw ApiException(
        ApiHataTuru.yetkisiz,
        durumKodu: kod,
        ayrinti: ayrinti,
      );
    } else if (kod == 404) {
      throw ApiException(
        ApiHataTuru.bulunamadi,
        durumKodu: kod,
        ayrinti: ayrinti,
      );
    } else {
      throw ApiException(ApiHataTuru.sunucu, durumKodu: kod, ayrinti: ayrinti);
    }
  }

  String _govdeyiOku(http.Response yanit) =>
      // Turkce karakterlerin dogru gorunmesi icin govde UTF-8 olarak cozulur.
      utf8.decode(yanit.bodyBytes, allowMalformed: true);

  Object? _jsonCoz(http.Response yanit, Uri adres) {
    final govde = _govdeyiOku(yanit);

    if (govde.trim().isEmpty) {
      throw ApiException(
        ApiHataTuru.gecersizVeri,
        durumKodu: yanit.statusCode,
        ayrinti: '$adres - boş yanıt',
      );
    }

    try {
      return jsonDecode(govde);
    } on FormatException catch (hata) {
      throw ApiException(
        ApiHataTuru.gecersizVeri,
        durumKodu: yanit.statusCode,
        ayrinti: '$adres - ${hata.message}',
      );
    }
  }

  /// Uygulama kapanırken bağlantıları serbest bırakır.
  void kapat() => _client.close();
}
