/// API isteğinde oluşabilecek hata türleri.
enum ApiHataTuru {
  baglanti,
  zamanAsimi,
  yetkisiz,
  bulunamadi,
  sunucu,
  gecersizVeri,
  dogrulama,
  girisBasarisiz,
  kayitBasarisiz,
  bilinmeyen,
}

/// API katmanının fırlattığı tek hata sınıfı. Ekranlar yalnızca bu sınıfı
/// yakalar; http, JSON veya zaman aşımı ayrıntılarını bilmek zorunda kalmaz.
class ApiException implements Exception {
  const ApiException(
    this.tur, {
    this.durumKodu,
    this.ayrinti,
    this.alanHatalari = const {},
  });

  final ApiHataTuru tur;

  /// Sunucudan gelen HTTP durum kodu (varsa).
  final int? durumKodu;

  /// Geliştiriciye yönelik teknik açıklama (ör. istek adresi).
  final String? ayrinti;

  /// 5. HAFTA: Sunucunun ModelState doğrulama hataları (alan adı -> mesajlar).
  /// Yalnızca [ApiHataTuru.dogrulama] türünde dolu olur.
  final Map<String, List<String>> alanHatalari;

  /// Tüm doğrulama mesajları tek liste hâlinde.
  List<String> get dogrulamaMesajlari =>
      alanHatalari.values.expand((mesajlar) => mesajlar).toList();

  /// Kullanıcıya gösterilecek anlaşılır mesaj. (switch ifadesi örneği)
  String get kullaniciMesaji => switch (tur) {
    ApiHataTuru.baglanti =>
      'Sunucuya bağlanılamadı. Web API çalışıyor mu kontrol edin.',
    ApiHataTuru.zamanAsimi =>
      'Sunucu zamanında yanıt vermedi. Lütfen tekrar deneyin.',
    ApiHataTuru.yetkisiz =>
      'Kıyafetlerini görmek için giriş yapman gerekiyor.',
    ApiHataTuru.bulunamadi => 'İstenen kayıt veya adres bulunamadı.',
    ApiHataTuru.sunucu => 'Sunucuda bir hata oluştu (kod: $durumKodu).',
    ApiHataTuru.gecersizVeri => 'Sunucudan gelen veri okunamadı.',
    ApiHataTuru.dogrulama =>
      dogrulamaMesajlari.isEmpty
          ? 'Gönderilen bilgiler sunucu tarafından kabul edilmedi.'
          : dogrulamaMesajlari.join('\n'),
    ApiHataTuru.girisBasarisiz => 'E-posta veya şifre hatalı.',
    ApiHataTuru.kayitBasarisiz =>
      'Kayıt tamamlanamadı. Bu e-posta adresi zaten kayıtlı olabilir.',
    ApiHataTuru.bilinmeyen => 'Beklenmeyen bir hata oluştu.',
  };

  /// Bağlantı kaynaklı hatalarda farklı ikon göstermek için.
  bool get baglantiHatasiMi =>
      tur == ApiHataTuru.baglanti || tur == ApiHataTuru.zamanAsimi;

  @override
  String toString() =>
      'ApiException($tur, durumKodu: $durumKodu, ayrinti: $ayrinti)';
}
