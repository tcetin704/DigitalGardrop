import 'dart:async';

import 'package:flutter/services.dart';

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
      tabanAdres = ApiAyarlari.adresiDogrula(
        tabanAdres ?? ApiAyarlari.tabanAdres,
      ),
      _zamanAsimi = zamanAsimi ?? ApiAyarlari.zamanAsimi;

  /// Web projesindeki Program.cs'de tanımlı oturum çerezinin adı.
  static const String oturumCerezAdi = 'DigitalGardrop.Identity';

  final http.Client _client;
  final String tabanAdres;
  final Duration _zamanAsimi;

  static const Duration _yuklemeZamanAsimi = Duration(seconds: 30);

  /// Çerez adı -> değeri.
  final Map<String, String> _cerezler = {};

  /// 5. HAFTA: POST/PUT/DELETE için sunucudan alınan antiforgery anahtarı.
  /// Oturuma bağlı olduğu için oturum değişince sıfırlanır.
  String? _antiforgeryAnahtari;

  /// ASP.NET Core'un JSON isteklerde beklediği antiforgery başlığı.
  static const String antiforgeryBaslikAdi = 'RequestVerificationToken';

  static const Map<String, String> _apiBasliklari = {
    'Accept': 'application/json',
    // ASP.NET Core cerez dogrulamasi bu baslik varsa giris sayfasina
    // yonlendirmek yerine dogrudan 401 dondurur.
    'X-Requested-With': 'XMLHttpRequest',
  };

  /// Sunucudan oturum çerezi alınmış mı?
  bool get oturumVar => _cerezler.containsKey(oturumCerezAdi);

  /// 6. HAFTA: Oturum açıkken sunucu 401 dönerse (çerezin süresi dolduysa)
  /// çağrılır. Uygulama bu bildirimle kullanıcıyı giriş ekranına yönlendirir.
  void Function()? oturumSuresiDoldu;

  // Eski bir isteğin geç yanıtı yeni oturumun çerezlerini değiştiremez.
  int _oturumNo = 0;

  /// Saklanan tüm çerezleri siler (çıkış yap).
  void oturumuKapat() {
    _oturumNo++;
    _okumalar.clear();
    _cerezler.clear();
    _antiforgeryAnahtari = null;
  }

  // Yalnızca devam eden aynı oturumdaki okumaları birleştir.
  final _okumalar = <String, Future<Object?>>{};
  Future<Object?> getJson(String yol) {
    final mevcut = _okumalar[yol];
    if (mevcut != null) return mevcut;
    late final Future<Object?> istek;
    istek = _oku(yol).whenComplete(() {
      if (identical(_okumalar[yol], istek)) _okumalar.remove(yol);
    });
    return _okumalar[yol] = istek;
  }

  Future<Object?> _oku(String yol) async {
    final adres = _adresOlustur(yol);
    final yanit = await _gonder('GET', adres, basliklar: _apiBasliklari);
    _durumKodunuKontrolEt(yanit, adres);
    return _jsonCoz(yanit, adres);
  }

  static const _ios = MethodChannel('digitalgardrop/ios');
  Future<void> iosEkrani(String yol) async {
    const yollar = {
      '/ClothingItems/Create',
      '/ClothingItems/CreateBatch',
      '/SocialModeration',
      '/Social/Mine',
      '/TryOn/Podium',
      '/StyleAssistant',
    };
    if (!yollar.contains(yol)) throw const ApiException(ApiHataTuru.yasak);
    if (!oturumVar) throw const ApiException(ApiHataTuru.yetkisiz);
    final no = _oturumNo;
    final viewer = yol == '/TryOn/Podium'
        ? await rootBundle.loadString('assets/podyum/model-viewer.min.js')
        : null;
    if (no != _oturumNo) {
      throw const ApiException(ApiHataTuru.oturumSuresiDoldu);
    }
    final sonuc = await _ios.invokeMethod<String>('sayfa', {
      'viewer': ?viewer,
      'adres': _adresOlustur(yol).toString(),
      'oturum': _cerezler[oturumCerezAdi],
    });
    if (sonuc == 'login') {
      oturumuKapat();
      oturumSuresiDoldu?.call();
      throw const ApiException(ApiHataTuru.oturumSuresiDoldu);
    }
  }

  // Yalnızca yetkili API üzerinden özel sonuç görseli.
  Future<Uint8List> denemeGorseli(String kimlik) async {
    if (!RegExp(r'^[a-fA-F0-9-]{36}$').hasMatch(kimlik)) {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    }
    return _resim('/api/tryon/$kimlik/image');
  }

  Future<Uint8List> profilOnYuz() => _resim('/api/tryon/profile/front');
  Future<Uint8List> sosyalResim(int id, int parca) =>
      _resim('/Social/Photo/$id?pieceId=$parca', sosyal: true);
  Future<Uint8List> _resim(String yol, {bool sosyal = false}) async {
    final adres = _adresOlustur(yol);
    final yanit = await _gonder(
      'GET',
      adres,
      basliklar: {'Accept': sosyal ? 'image/*' : 'image/jpeg'},
    );
    _durumKodunuKontrolEt(yanit, adres);
    final tip = yanit.headers['content-type']?.split(';').first;
    if (sosyal &&
        const ['image/jpeg', 'image/png', 'image/webp'].contains(tip) &&
        yanit.bodyBytes.length <= 5242880 &&
        yanit.bodyBytes.isNotEmpty) {
      return yanit.bodyBytes;
    }
    if (tip != 'image/jpeg' ||
        yanit.bodyBytes.length > 5242880 ||
        yanit.bodyBytes.length < 3 ||
        yanit.bodyBytes[0] != 255 ||
        yanit.bodyBytes[1] != 216) {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    }
    return yanit.bodyBytes;
  }

  // 5. HAFTA: YAZMA ISTEKLERI (POST / PUT / DELETE)

  /// JSON gövdeli POST isteği; sunucunun döndürdüğü JSON'u verir (201).
  Future<Object?> postJson(String yol, Object govde) =>
      _yazmaIstegi('POST', yol, govde: govde);

  /// JSON gövdeli PUT isteği; başarılıysa genellikle gövde boştur (204).
  Future<Object?> putJson(String yol, Object govde) =>
      _yazmaIstegi('PUT', yol, govde: govde);

  /// DELETE isteği; başarılıysa gövde boştur (204).
  Future<void> deleteIstegi(String yol) => _yazmaIstegi('DELETE', yol);

  /// 6. HAFTA: Dosyayı multipart/form-data ile POST eder (fotoğraf yükleme).
  Future<Object?> postDosya(
    String yol, {
    required String alanAdi,
    required List<int> baytlar,
    required String dosyaAdi,
    Map<String, String> alanlar = const {},
  }) => _yazmaIstegi(
    'POST',
    yol,
    dosya: (
      dosyalar: {alanAdi: (baytlar: baytlar, ad: dosyaAdi)},
      alanlar: alanlar,
    ),
  );

  Future<Object?> formGonder(
    String yol,
    Map<String, String> alanlar, {
    Map<String, List<int>> dosyalar = const {},
  }) => _yazmaIstegi(
    'POST',
    yol,
    dosya: (
      alanlar: alanlar,
      dosyalar: {
        for (final e in dosyalar.entries) e.key: (ad: e.key, baytlar: e.value),
      },
    ),
  );

  /// 6. HAFTA: Oturum gerektirmeyen JSON POST (giriş ve kayıt).
  /// Henüz oturum olmadığı için antiforgery anahtarı gönderilmez; sunucu
  /// bu uç noktalarda yalnızca application/json kabul eder.
  Future<Object?> postJsonOturumsuz(String yol, Object govde) async {
    final adres = _adresOlustur(yol);
    final yanit = await _gonder(
      'POST',
      adres,
      basliklar: {
        ..._apiBasliklari,
        'Content-Type': 'application/json; charset=utf-8',
      },
      jsonGovde: govde,
    );
    _durumKodunuKontrolEt(yanit, adres);
    _okumalar.clear();
    if (_govdeyiOku(yanit).trim().isEmpty) {
      return null;
    }
    return _jsonCoz(yanit, adres);
  }

  /// 6. HAFTA: Sunucu tarafında oturumu kapatır (POST [yol]) ve yerel
  /// çerezleri siler. Sunucuya ulaşılamasa veya oturumun süresi zaten
  /// dolmuşsa bile yerel oturum kapatılır; bu durumda "oturum süresi doldu"
  /// bildirimi gönderilmez, çünkü kullanıcı zaten çıkış yapıyor.
  Future<void> sunucudaOturumuKapat(String yol) async {
    if (!oturumVar) {
      oturumuKapat();
      return;
    }
    final bildirim = oturumSuresiDoldu;
    oturumSuresiDoldu = null;
    try {
      await _yazmaIstegi('POST', yol);
    } on ApiException {
      // Yerel oturum yine de kapatilir.
    } finally {
      oturumSuresiDoldu = bildirim;
      oturumuKapat();
    }
  }

  /// Backend POST/PUT/DELETE'te [ValidateAntiForgeryToken] ister. Anahtar
  /// sunucu tarafından reddedilirse (doğrulama hatası olmayan 400) yeni
  /// anahtarla bir kez daha denenir.
  Future<Object?> _yazmaIstegi(
    String metot,
    String yol, {
    Object? govde,
    _Dosya? dosya,
  }) async {
    final adres = _adresOlustur(yol);
    var yanit = await _yazmaIsteginiGonder(
      metot,
      adres,
      govde,
      dosya,
      yenile: false,
    );

    if (yanit.statusCode == 400 &&
        _dogrulamaHatalari(yanit).isEmpty &&
        !yol.startsWith('/api/tryon') &&
        const <String?>{
          null,
          "Bad Request",
        }.contains(_problemAciklamasi(yanit))) {
      yanit = await _yazmaIsteginiGonder(
        metot,
        adres,
        govde,
        dosya,
        yenile: true,
      );
    }

    _durumKodunuKontrolEt(yanit, adres);
    _okumalar.clear();
    if (_govdeyiOku(yanit).trim().isEmpty) {
      return null;
    }
    return _jsonCoz(yanit, adres);
  }

  Future<http.Response> _yazmaIsteginiGonder(
    String metot,
    Uri adres,
    Object? govde,
    _Dosya? dosya, {
    required bool yenile,
  }) async {
    final anahtar = await _antiforgeryAnahtariAl(yenile: yenile);
    if (dosya != null) {
      final istek = http.MultipartRequest(metot, adres)
        ..headers.addAll({..._apiBasliklari, antiforgeryBaslikAdi: anahtar})
        ..fields.addAll(dosya.alanlar)
        ..files.addAll(
          dosya.dosyalar.entries.map(
            (e) => http.MultipartFile.fromBytes(
              e.key,
              e.value.baytlar,
              filename: e.value.ad,
            ),
          ),
        );
      // Fotograf yuklemesi daha uzun surebilir.
      return _istekGonder(istek, adres, zamanAsimi: _yuklemeZamanAsimi);
    }
    return _gonder(
      metot,
      adres,
      basliklar: {
        ..._apiBasliklari,
        antiforgeryBaslikAdi: anahtar,
        if (govde != null) 'Content-Type': 'application/json; charset=utf-8',
      },
      jsonGovde: govde,
    );
  }

  Future<String> _antiforgeryAnahtariAl({required bool yenile}) async {
    final kayitli = _antiforgeryAnahtari;
    if (kayitli != null && !yenile) {
      return kayitli;
    }
    final json = await getJson('/api/clothingitems/antiforgery-token');
    final anahtar = json is Map ? json['requestToken'] : null;
    if (anahtar is! String || anahtar.isEmpty) {
      throw const ApiException(
        ApiHataTuru.gecersizVeri,
        ayrinti: 'Antiforgery anahtarı alınamadı.',
      );
    }
    _antiforgeryAnahtari = anahtar;
    return anahtar;
  }

  /// Tam görsel adresini sunucunun sakladığı göreli biçime ("/uploads/...")
  /// geri çevirir. Düzenleme isteğinde görselin bozulmaması için kullanılır.
  String? goreliGorselAdresi(String? adres) {
    if (adres == null || adres.trim().isEmpty) {
      return null;
    }
    final temiz = adres.trim();
    if (temiz.startsWith('$_temizTaban/')) {
      return temiz.substring(_temizTaban.length);
    }
    return temiz;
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
    Object? jsonGovde,
  }) async {
    final istek = http.Request(metot, adres)..headers.addAll(basliklar);
    if (jsonGovde != null) {
      istek.body = jsonEncode(jsonGovde);
    }
    return _istekGonder(
      istek,
      adres,
      zamanAsimi:
          adres.path.startsWith('/api/styleassistant/') ||
              adres.path.endsWith('/3d')
          ? const Duration(seconds: 70)
          : null,
    );
  }

  /// Tüm istekler için ortak adım: çerezleri ekle, yönlendirmeyi takip etme,
  /// zaman aşımıyla gönder, gelen çerezleri sakla, hataları çevir.
  Future<http.Response> _istekGonder(
    http.BaseRequest istek,
    Uri adres, {
    Duration? zamanAsimi,
  }) async {
    final baslangic = _oturumNo;
    final sure = zamanAsimi ?? _zamanAsimi;
    istek.followRedirects = false;
    if (_cerezler.isNotEmpty) {
      istek.headers['Cookie'] = _cerezBasligi();
    }

    try {
      final akis = await _client.send(istek).timeout(sure);
      final yanit = await http.Response.fromStream(akis).timeout(sure);
      if (baslangic != _oturumNo) {
        throw const ApiException(ApiHataTuru.oturumSuresiDoldu);
      }
      // Sunucu 401 ile birlikte çerezi yenileyebilir veya silebilir.
      final oturumAcikti = oturumVar;
      _cerezleriKaydet(yanit);
      final kod = yanit.statusCode;
      final giriseDondu =
          kod >= 300 &&
          kod < 400 &&
          (yanit.headers['location'] ?? '').contains('/Account/Login');
      if ((oturumAcikti || oturumVar) && (kod == 401 || giriseDondu)) {
        oturumuKapat();
        oturumSuresiDoldu?.call();
        throw ApiException(
          ApiHataTuru.oturumSuresiDoldu,
          durumKodu: kod,
          ayrinti: adres.toString(),
        );
      }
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
      if (cerez.key == oturumCerezAdi) {
        // Oturum degisti: eski antiforgery anahtari artik gecersiz.
        _antiforgeryAnahtari = null;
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
    } else if (kod == 400) {
      // ASP.NET Core ModelState hatalari: {"errors": {"Name": ["..."]}}
      throw ApiException(
        ApiHataTuru.dogrulama,
        durumKodu: kod,
        ayrinti: ayrinti,
        alanHatalari: _dogrulamaHatalari(yanit),
        sunucuMesaji: _problemAciklamasi(yanit),
      );
    } else if (kod == 403) {
      throw ApiException(
        ApiHataTuru.yasak,
        durumKodu: kod,
        ayrinti: ayrinti,
        sunucuMesaji: _problemAciklamasi(yanit),
      );
    } else if (kod == 401) {
      throw ApiException(
        ApiHataTuru.yetkisiz,
        durumKodu: kod,
        ayrinti: ayrinti,
        sunucuMesaji: _problemAciklamasi(yanit),
      );
    } else if (kod == 409) {
      throw ApiException(
        ApiHataTuru.cakisma,
        durumKodu: kod,
        ayrinti: ayrinti,
        sunucuMesaji: _problemAciklamasi(yanit),
      );
    } else if (kod == 404) {
      throw ApiException(
        ApiHataTuru.bulunamadi,
        durumKodu: kod,
        ayrinti: ayrinti,
      );
    } else {
      // 423 (hesap kilitli) gibi diger kodlarin aciklamasi da saklanir.
      throw ApiException(
        ApiHataTuru.sunucu,
        durumKodu: kod,
        ayrinti: ayrinti,
        sunucuMesaji: _problemAciklamasi(yanit),
      );
    }
  }

  /// ProblemDetails yanıtındaki "errors" alanını okur; yoksa boş döner.
  Map<String, List<String>> _dogrulamaHatalari(http.Response yanit) {
    try {
      final json = jsonDecode(_govdeyiOku(yanit));
      final hatalar = json is Map ? json['errors'] : null;
      if (hatalar is! Map) {
        return const {};
      }
      return {
        for (final giris in hatalar.entries)
          giris.key.toString(): giris.value is List
              ? (giris.value as List).map((m) => m.toString()).toList()
              : [giris.value.toString()],
      };
    } on FormatException {
      return const {};
    }
  }

  /// ProblemDetails yanıtındaki "detail" (yoksa "title") metni.
  String? _problemAciklamasi(http.Response yanit) {
    try {
      final json = jsonDecode(_govdeyiOku(yanit));
      if (json is Map) {
        final aciklama = json['detail'] ?? json['message'] ?? json['title'];
        if (aciklama is String && aciklama.trim().isNotEmpty) {
          return aciklama.trim();
        }
      }
    } on FormatException {
      return null;
    }
    return null;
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

/// Yüklenecek dosya bilgisi.
typedef _Dosya = ({
  Map<String, ({List<int> baytlar, String ad})> dosyalar,
  Map<String, String> alanlar,
});
