/// API isteğinde oluşabilecek hata türleri.
enum ApiHataTuru {
  baglanti,
  zamanAsimi,
  yetkisiz,
  oturumSuresiDoldu,
  yasak,
  cakisma,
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
    this.sunucuMesaji,
  });

  /// 6. HAFTA: Sunucunun ProblemDetails "detail" (yoksa "title") açıklaması
  /// (ör. 409 "Bu kategoride kıyafet bulunduğu için silinemez." veya
  /// 423 "Çok fazla hatalı giriş yaptınız...").
  final String? sunucuMesaji;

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
    ApiHataTuru.oturumSuresiDoldu =>
      'Oturumunun süresi doldu. Lütfen tekrar giriş yap.',
    ApiHataTuru.yasak => 'Bu işlem için yetkin yok.',
    ApiHataTuru.cakisma => sunucuMesaji ?? 'İşlem mevcut verilerle çakışıyor.',
    ApiHataTuru.yetkisiz =>
      'Kıyafetlerini görmek için giriş yapman gerekiyor.',
    ApiHataTuru.bulunamadi => 'İstenen kayıt veya adres bulunamadı.',
    ApiHataTuru.sunucu => 'Sunucuda bir hata oluştu (kod: $durumKodu).',
    ApiHataTuru.gecersizVeri => 'Sunucudan gelen veri okunamadı.',
    ApiHataTuru.dogrulama =>
      dogrulamaMesajlari.isEmpty
          ? 'Gönderilen bilgiler sunucu tarafından kabul edilmedi.'
          : dogrulamaMesajlari.join('\n'),
    ApiHataTuru.girisBasarisiz => sunucuMesaji ?? 'E-posta veya şifre hatalı.',
    ApiHataTuru.kayitBasarisiz =>
      'Kayıt tamamlanamadı. Bu e-posta adresi zaten kayıtlı olabilir.',
    ApiHataTuru.bilinmeyen => 'Beklenmeyen bir hata oluştu.',
  };

  /// Bağlantı kaynaklı hatalarda farklı ikon göstermek için.
  /// Giriş yapılması gereken durumlar (hiç oturum yok veya süresi doldu).
  bool get girisGerekli =>
      tur == ApiHataTuru.yetkisiz || tur == ApiHataTuru.oturumSuresiDoldu;

  bool get baglantiHatasiMi =>
      tur == ApiHataTuru.baglanti || tur == ApiHataTuru.zamanAsimi;

  @override
  String toString() =>
      'ApiException($tur, durumKodu: $durumKodu, ayrinti: $ayrinti)';
}
