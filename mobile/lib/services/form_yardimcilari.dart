// 4. HAFTA: ASP.NET Core cerez yardimcilari
//
// Web projesi oturumu Identity cereziyle (DigitalGardrop.Identity) tutar.
// 6. haftadan itibaren mobil giris JSON API ile yapilir
// (POST /api/account/login); sunucunun verdigi cerez saklanip sonraki
// API isteklerinde gonderilir. Bu dosya Set-Cookie basliklarini ayristirir.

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
