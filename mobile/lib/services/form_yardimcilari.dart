// 4. HAFTA: ASP.NET Core cerez ve form yardimcilari
//
// Web projesi girisi bir MVC formu (/Account/Login) ve cerez ile yapar.
// Mobil uygulama bu akisi taklit eder:
//   1) Giris sayfasini al, gizli guvenlik anahtarini (antiforgery) bul
//   2) Formu bu anahtar ve cerezle gonder
//   3) Sunucunun verdigi oturum cerezini sonraki API isteklerinde kullan

/// Formdaki gizli antiforgery alanının adı.
const String antiforgeryAlanAdi = '__RequestVerificationToken';

/// HTML içindeki gizli antiforgery alanının değerini bulur; yoksa null.
String? antiforgeryTokeniBul(String html) {
  final inputDesen = RegExp(
    '<input[^>]*name="$antiforgeryAlanAdi"[^>]*>',
    caseSensitive: false,
  );
  final input = inputDesen.firstMatch(html)?.group(0);
  if (input == null) {
    return null;
  }

  final deger = RegExp('value="([^"]*)"').firstMatch(input)?.group(1);
  if (deger == null || deger.isEmpty) {
    return null;
  }
  return deger;
}

/// Birleştirilmiş Set-Cookie başlığını tek tek çerezlere ayırır.
///
/// http paketi birden fazla Set-Cookie başlığını virgülle birleştirir.
/// "expires=Thu, 01 Jan 1970" gibi tarihlerde de virgül olduğu için
/// yalnızca ardından "ad=" gelen virgüllerden bölünür.
List<String> setCookieBasliklariniAyir(String birlesikBaslik) {
  return birlesikBaslik
      .split(RegExp(r',(?=\s*[^;,=\s]+=)'))
      .map((parca) => parca.trim())
      .where((parca) => parca.isNotEmpty)
      .toList();
}

/// "ad=deger; path=/; httponly" biçimindeki çerezin ad ve değerini döndürür.
/// Biçim hatalıysa null döner.
MapEntry<String, String>? cerezAyristir(String setCookie) {
  final ilkKisim = setCookie.split(';').first;
  final esittir = ilkKisim.indexOf('=');
  if (esittir <= 0) {
    return null;
  }
  final ad = ilkKisim.substring(0, esittir).trim();
  final deger = ilkKisim.substring(esittir + 1).trim();
  return MapEntry(ad, deger);
}

/// Çerez silme talimatı mı? (boş değer veya geçmiş tarihli expires)
bool cerezSilinsinMi(String setCookie) {
  final cerez = cerezAyristir(setCookie);
  if (cerez == null || cerez.value.isEmpty) {
    return true;
  }
  return setCookie.toLowerCase().contains('expires=thu, 01 jan 1970');
}
