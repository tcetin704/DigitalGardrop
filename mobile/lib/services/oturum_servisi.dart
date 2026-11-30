import '../models/hesap_bilgisi.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'form_yardimcilari.dart';

/// 4. HAFTA: Giriş, kayıt ve çıkış işlemleri.
///
/// Web projesinde ayrı bir JSON giriş uç noktası yoktur; giriş ve kayıt
/// MVC formlarıyla (/Account/Login, /Account/Register) yapılır ve formlar
/// antiforgery koruması içerir. Bu sınıf aynı formu mobil uygulamadan
/// gönderir; başarılı girişte sunucunun verdiği oturum çerezi [ApiClient]
/// içinde saklanır ve /api/clothingitems isteklerinde kullanılır.
class OturumServisi {
  OturumServisi(this._api);

  static const String girisYolu = '/Account/Login';
  static const String kayitYolu = '/Account/Register';

  final ApiClient _api;

  bool get girisYapildi => _api.oturumVar;

  /// 6. HAFTA: Son alınan hesap bilgisi (profil ve yönetici menüsü için).
  HesapBilgisi? _hesap;
  HesapBilgisi? get hesap => _hesap;

  /// 6. HAFTA: GET /api/account/me
  Future<HesapBilgisi> hesapBilgisiniGetir() async {
    final json = await _api.getJson('/api/account/me');
    if (json is! Map<String, dynamic>) {
      throw const ApiException(
        ApiHataTuru.gecersizVeri,
        ayrinti: 'Hesap bilgisi nesnesi bekleniyordu.',
      );
    }
    try {
      return _hesap = HesapBilgisi.fromJson(json);
    } on FormatException catch (hata) {
      throw ApiException(ApiHataTuru.gecersizVeri, ayrinti: hata.message);
    }
  }

  /// 6. HAFTA: Oturum açıkken sunucu 401 dönerse [bildirim] çağrılır.
  void oturumSuresiDolunca(void Function() bildirim) {
    _api.oturumSuresiDoldu = () {
      _hesap = null;
      bildirim();
    };
  }

  /// Başarılıysa sessizce tamamlanır, değilse [ApiException] fırlatır.
  Future<void> girisYap({
    required String eposta,
    required String sifre,
  }) async {
    final token = await _formAnahtariAl(girisYolu);

    final yanit = await _api.postForm(girisYolu, {
      'Email': eposta.trim(),
      'Password': sifre,
      antiforgeryAlanAdi: token,
    });

    // Basarili giris: sunucu 302 ile ana sayfaya yonlendirir ve
    // oturum cerezini gonderir.
    if (_yonlendirmeMi(yanit.statusCode) && _api.oturumVar) {
      return;
    }
    // Hatali bilgi: sunucu formu hata mesajiyla yeniden gosterir (200).
    if (yanit.statusCode == 200) {
      throw const ApiException(ApiHataTuru.girisBasarisiz);
    }
    throw ApiException(
      ApiHataTuru.sunucu,
      durumKodu: yanit.statusCode,
      ayrinti: girisYolu,
    );
  }

  /// Başarılıysa sessizce tamamlanır; ardından [girisYap] çağrılmalıdır.
  Future<void> kayitOl({
    required String kullaniciAdi,
    required String eposta,
    required String sifre,
    required String sifreTekrari,
  }) async {
    final token = await _formAnahtariAl(kayitYolu);

    final yanit = await _api.postForm(kayitYolu, {
      'DisplayName': kullaniciAdi.trim(),
      'Email': eposta.trim(),
      'Password': sifre,
      'ConfirmPassword': sifreTekrari,
      antiforgeryAlanAdi: token,
    });

    // Basarili kayit: sunucu giris sayfasina yonlendirir.
    if (_yonlendirmeMi(yanit.statusCode)) {
      return;
    }
    // Dogrulama hatasi veya kayitli e-posta: form yeniden gosterilir.
    if (yanit.statusCode == 200) {
      throw const ApiException(ApiHataTuru.kayitBasarisiz);
    }
    throw ApiException(
      ApiHataTuru.sunucu,
      durumKodu: yanit.statusCode,
      ayrinti: kayitYolu,
    );
  }

  /// Oturum çerezini siler.
  void cikisYap() {
    _hesap = null;
    _api.oturumuKapat();
  }

  /// Form sayfasını alıp gizli antiforgery anahtarını çıkarır.
  /// Sayfa alınırken sunucunun antiforgery çerezi de saklanır.
  Future<String> _formAnahtariAl(String yol) async {
    final html = await _api.getHtml(yol);
    final token = antiforgeryTokeniBul(html);
    if (token == null) {
      throw ApiException(
        ApiHataTuru.gecersizVeri,
        ayrinti: '$yol sayfasında güvenlik anahtarı bulunamadı.',
      );
    }
    return token;
  }

  bool _yonlendirmeMi(int kod) => kod == 301 || kod == 302 || kod == 303;
}
