import '../models/hesap_bilgisi.dart';
import 'api_client.dart';
import 'api_exception.dart';

/// Giriş, kayıt ve çıkış işlemleri.
///
/// 6. HAFTA: Mobil uygulama HTML formları yerine web projesindeki JSON
/// hesap API'sini (`AccountApiController`) kullanır:
///   - POST /api/account/login    → 200 + hesap bilgisi + oturum çerezi
///   - POST /api/account/register → 201 (otomatik giriş yapılmaz)
///   - POST /api/account/logout   → 204, sunucu oturumu kapatır
/// Oturum yine ASP.NET Core Identity çerezidir (`DigitalGardrop.Identity`);
/// [ApiClient] çerezi saklar ve /api isteklerinde gönderir.
class OturumServisi {
  OturumServisi(this._api);

  static const String girisYolu = '/api/account/login';
  static const String kayitYolu = '/api/account/register';
  static const String cikisYolu = '/api/account/logout';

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
  /// Hatalı bilgi (401) ve kilitli hesap (423) [ApiHataTuru.girisBasarisiz]
  /// olarak, sunucunun mesajıyla birlikte bildirilir.
  Future<void> girisYap({
    required String eposta,
    required String sifre,
  }) async {
    // Onceki oturumdan kalan cerezler yeni giriste kullanilmaz.
    _api.oturumuKapat();
    _hesap = null;

    final Object? json;
    try {
      json = await _api.postJsonOturumsuz(girisYolu, {
        'email': eposta.trim(),
        'password': sifre,
      });
    } on ApiException catch (hata) {
      if (hata.durumKodu == 401 || hata.durumKodu == 423) {
        throw ApiException(
          ApiHataTuru.girisBasarisiz,
          durumKodu: hata.durumKodu,
          ayrinti: girisYolu,
          sunucuMesaji: hata.sunucuMesaji,
        );
      }
      rethrow;
    }

    if (!_api.oturumVar) {
      throw const ApiException(
        ApiHataTuru.gecersizVeri,
        ayrinti: 'Sunucu oturum çerezi göndermedi.',
      );
    }

    // Yanittaki hesap bilgisi profil ve yonetici menusu icin saklanir;
    // okunamazsa daha sonra /api/account/me ile alinir.
    if (json is Map<String, dynamic>) {
      try {
        _hesap = HesapBilgisi.fromJson(json);
      } on FormatException {
        _hesap = null;
      }
    }
  }

  /// Başarılıysa sessizce tamamlanır; ardından [girisYap] çağrılmalıdır.
  /// Sunucu doğrulama hatalarını (kayıtlı e-posta, parola kuralları)
  /// [ApiHataTuru.dogrulama] ile alan mesajlarıyla birlikte bildirir.
  Future<void> kayitOl({
    required String kullaniciAdi,
    required String eposta,
    required String sifre,
    required String sifreTekrari,
  }) async {
    await _api.postJsonOturumsuz(kayitYolu, {
      'displayName': kullaniciAdi.trim(),
      'email': eposta.trim(),
      'password': sifre,
      'confirmPassword': sifreTekrari,
    });
  }

  /// 6. HAFTA: Sunucuda oturumu kapatır (POST /api/account/logout) ve
  /// yerel çerezi siler. Sunucuya ulaşılamasa da yerel oturum kapanır.
  Future<void> cikisYap() async {
    _hesap = null;
    await _api.sunucudaOturumuKapat(cikisYolu);
  }
}
