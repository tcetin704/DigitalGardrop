import 'package:flutter/foundation.dart';

/// 4. HAFTA: Web API bağlantı ayarları.
///
/// Taban adreste gizli anahtar veya parola bulunmaz.
class ApiAyarlari {
  ApiAyarlari._();

  /// Çalıştırırken elle adres vermek için:
  ///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:5038
  static const String _tanimliAdres = String.fromEnvironment('API_BASE_URL');

  /// Web projesindeki launchSettings.json "http" profilinin portu.
  static const int port = 5038;

  /// Platforma göre varsayılan taban adres:
  /// - Android emülatörü bilgisayara 10.0.2.2 adresiyle ulaşır
  ///   (emülatörün içindeki "localhost" emülatörün kendisidir).
  /// - iOS Simulator bilgisayarla aynı ağı paylaştığı için localhost yeterli.
  static String get tabanAdres {
    if (_tanimliAdres.isNotEmpty) {
      return _tanimliAdres;
    }
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      return 'http://10.0.2.2:$port';
    }
    return 'http://localhost:$port';
  }

  /// 6. HAFTA: Gerçek kullanımda HTTPS zorunluluğu.
  ///
  /// Yayın (release) sürümünde taban adres `https://` ile başlamalıdır;
  /// parola ve oturum çerezi şifrelenmemiş bağlantıyla gönderilmez.
  /// Geliştirmede (debug/profile) emülatör ve simülatör yerel Web API'ye
  /// `http://` ile bağlanabilir. Uygun değilse [ArgumentError] fırlatır.
  static String adresiDogrula(String adres, {bool? yayinSurumu}) {
    final yayin = yayinSurumu ?? kReleaseMode;
    final uri = Uri.tryParse(adres.trim());
    if (uri == null || !uri.hasScheme || uri.host.isEmpty) {
      throw ArgumentError.value(adres, 'API_BASE_URL', 'Geçersiz API adresi');
    }
    if (yayin && uri.scheme != 'https') {
      throw ArgumentError.value(
        adres,
        'API_BASE_URL',
        'Yayın sürümünde API adresi https:// ile başlamalıdır',
      );
    }
    return adres.trim();
  }

  /// Sunucu bu süre içinde yanıt vermezse istek iptal edilir.
  static const Duration zamanAsimi = Duration(seconds: 8);
}
