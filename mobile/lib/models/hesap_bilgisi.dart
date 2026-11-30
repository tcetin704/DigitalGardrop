import 'json_yardimcilari.dart';

/// 6. HAFTA: Oturum açmış kullanıcının hesap bilgileri
/// (`GET /api/account/me`).
class HesapBilgisi {
  const HesapBilgisi({
    required this.id,
    required this.ad,
    required this.eposta,
    this.roller = const [],
    this.profilFotografi,
  });

  final int id;
  final String ad;
  final String eposta;
  final List<String> roller;
  final String? profilFotografi;

  bool get yoneticiMi => roller.contains('Admin');

  /// Profil ekranındaki yuvarlak resim için baş harfler.
  String get basHarfler {
    final parcalar = ad.trim().split(RegExp(r'\s+'));
    final harfler = parcalar
        .where((p) => p.isNotEmpty)
        .take(2)
        .map((p) => p.substring(0, 1).toUpperCase())
        .join();
    return harfler.isEmpty ? '?' : harfler;
  }

  /// id ve email zorunludur; ad yoksa e-postanın @ öncesi kullanılır.
  factory HesapBilgisi.fromJson(Map<String, dynamic> json) {
    final eposta = zorunluString(json, 'email');
    final rolListesi = json['roles'];
    final roller = rolListesi is List
        ? rolListesi.whereType<String>().toList()
        : <String>[];
    // Bazi surumler yalnizca isAdmin alanini dondurebilir.
    if (json['isAdmin'] == true && !roller.contains('Admin')) {
      roller.add('Admin');
    }
    return HesapBilgisi(
      id: zorunluInt(json, 'id'),
      ad: istegeBagliString(json, 'displayName') ?? eposta.split('@').first,
      eposta: eposta,
      roller: roller,
      profilFotografi: istegeBagliString(json, 'profileImageUrl'),
    );
  }
}
