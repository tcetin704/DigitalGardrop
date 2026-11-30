// Bu dosya 2. hafta Dart konsol alistirmalarini icerir.
// Calistirma: dart run lib/hafta2_dart_temelleri.dart
// print() kullanimi yalnizca egitim amaclidir.
// ignore_for_file: avoid_print

void main() {
  // 1. TEMEL VERI TIPLERI

  String kiyafetAdi = 'Siyah Basic Tişört';
  String kategori = 'Üst Giyim';
  String renk = 'Siyah';

  int kiyafetSayisi = 3;
  double fiyat = 249.90;
  bool favoriMi = true;

  print('=== DİJİTAL GARDIROP ===');
  print('Kıyafet: $kiyafetAdi');
  print('Kategori: $kategori');
  print('Renk: $renk');
  print('Toplam kıyafet: $kiyafetSayisi');
  print('Fiyat: $fiyat TL');
  print('Favori mi: $favoriMi');

  // 2. VAR, FINAL VE CONST

  var mevsim = 'Yaz';
  final String kullaniciAdi = 'Demo Kullanıcı';
  const int maksimumKiyafetSayisi = 100;

  print('\n=== DEĞİŞKENLER ===');
  print('Mevsim: $mevsim');
  print('Kullanıcı: $kullaniciAdi');
  print('Kapasite: $maksimumKiyafetSayisi');

  mevsim = 'İlkbahar';
  print('Güncellenen mevsim: $mevsim');

  // 3. NULL SAFETY

  String? desen;

  print('\n=== NULL SAFETY ===');
  print('Desen: ${desen ?? "Belirtilmedi"}');

  desen = 'Düz';
  print('Güncel desen: $desen');

  // 4. ARITMETIK OPERATORLER

  int yeniEklenenKiyafet = 2;
  int toplamKiyafet = kiyafetSayisi + yeniEklenenKiyafet;

  double indirimOrani = 0.20;
  double indirimliFiyat = fiyat * (1 - indirimOrani);

  print('\n=== HESAPLAMALAR ===');
  print('Yeni toplam kıyafet: $toplamKiyafet');
  print('İndirimli fiyat: ${indirimliFiyat.toStringAsFixed(2)} TL');

  // 5. KARSILASTIRMA VE MANTIKSAL OPERATORLER

  bool kapasiteUygunMu = toplamKiyafet < maksimumKiyafetSayisi;

  bool favoriVeUygunMu = favoriMi && kapasiteUygunMu;

  print('\n=== KONTROLLER ===');
  print('Kapasite uygun mu: $kapasiteUygunMu');
  print('Favori ve kapasite uygun mu: $favoriVeUygunMu');

  // 6. STRING INTERPOLATION

  String ozet =
      '$kullaniciAdi adlı kullanıcının gardırobunda '
      '$toplamKiyafet kıyafet bulunuyor.';

  print('\n=== GARDIROP ÖZETİ ===');
  print(ozet);

  // 7. NUM TIPI (int ve double degerlerin ortak ust tipi)

  num kiyafetId = 42; // int deger
  num puan = 4.5; // double deger
  num toplam = toplamPuan([5, 4.5, 3]);

  print('\n=== NUM TİPİ ===');
  print('Kıyafet Id: $kiyafetId (${kiyafetId.runtimeType})');
  print('Puan: $puan (${puan.runtimeType})');
  print('Toplam puan: $toplam');

  // 8. TIP DONUSUMLERI: int.parse, double.parse, toString

  print('\n=== TİP DÖNÜŞÜMLERİ ===');
  int adet = adetCoz('3');
  double formdakiFiyat = fiyatCoz('249,90');
  String adetMetni = adet.toString();

  print('int.parse("3") -> $adet');
  print('double.parse("249,90") -> $formdakiFiyat');
  print('toString() -> "$adetMetni" (${adetMetni.runtimeType})');
  print('Biçimli fiyat: ${fiyatMetni(formdakiFiyat)}');

  // Hatali tip atamasi fark edildi ve duzeltildi:
  // int hataliAdet = '3';      // DERLEME HATASI: String, int'e atanamaz
  int duzeltilmisAdet = int.parse('3'); // donusumle duzeltildi
  print('Düzeltilmiş adet: $duzeltilmisAdet');

  // 9. ?. VE ! OPERATORLERI

  String? gorselAdresi; // henuz gorsel eklenmedi
  String? seciliKategori; // henuz kategori secilmedi

  print('\n=== ?. VE ! OPERATÖRLERİ ===');
  print('Görsel dosyası: ${gorselDosyaAdi(gorselAdresi) ?? "Görsel yok"}');
  print('Açıklama uzunluğu: ${aciklamaUzunlugu(null)}');
  print('Kategori: ${kategoriBasligi(seciliKategori)}');

  gorselAdresi = '/uploads/clothing/1/tisort.jpg';
  seciliKategori = 'Üst Giyim';
  print('Görsel dosyası: ${gorselDosyaAdi(gorselAdresi)}');
  // ! yalnizca degerin null olmadigindan emin olunca kullanilir.
  print('Kategori (!): ${kesinKategori(seciliKategori)}');

  // 10. SINIR DURUMLARI: basarisiz donusum, null, tip uyusmazligi

  print('\n=== SINIR DURUMLARI ===');

  // a) Basarisiz donusum: parse hata firlatir, tryParse null doner.
  try {
    adetCoz('üç');
  } on FormatException catch (hata) {
    print('int.parse("üç") hatası: ${hata.message}');
  }
  print('int.tryParse("üç") -> ${guvenliAdetCoz('üç')}');
  print('Güvenli adet: ${guvenliAdetCoz('üç') ?? 0}');

  // b) Null degerde ! kullanmak calisma zamani hatasidir.
  try {
    kesinKategori(null);
  } on TypeError {
    print('null değerde ! kullanımı TypeError fırlattı.');
  }

  // c) Tip uyusmazligi: as ile yanlis tipe cevirme hatasi.
  try {
    intOlarakAl('3');
  } on TypeError {
    print('"3" metni "as int" ile int yapılamaz (TypeError).');
  }
  print('is ile güvenli kontrol: ${degerTuru('3')}, ${degerTuru(3)}, '
      '${degerTuru(null)}');
  print('Güvenli çeviri: ${adedeCevir('3')}, ${adedeCevir(3.0)}');
}

// 2. HAFTA YARDIMCI FONKSIYONLARI
// (test/hafta2_dart_temelleri_test.dart dosyasinda test edilir)

/// int ve double değerleri birlikte toplar. (num tipi)
num toplamPuan(List<num> puanlar) {
  num toplam = 0;
  for (final puan in puanlar) {
    toplam += puan;
  }
  return toplam;
}

/// Metni int'e çevirir. Geçersizse FormatException fırlatır. (int.parse)
int adetCoz(String metin) => int.parse(metin.trim());

/// Metni double'a çevirir; Türkçe virgüllü yazımı da kabul eder.
/// Geçersizse FormatException fırlatır. (double.parse)
double fiyatCoz(String metin) => double.parse(metin.trim().replaceAll(',', '.'));

/// Geçersiz metinde hata yerine null döndürür. (güvenli dönüşüm)
int? guvenliAdetCoz(String metin) => int.tryParse(metin.trim());

/// Fiyatı iki ondalıklı metne çevirir. (toString / toStringAsFixed)
String fiyatMetni(double fiyat) => '${fiyat.toStringAsFixed(2)} TL';

/// Görsel adresi null ise null, değilse dosya adını döndürür. (?.)
String? gorselDosyaAdi(String? gorselAdresi) =>
    gorselAdresi?.split('/').last;

/// Açıklama yoksa 0 döndürür. (?. ve ?? birlikte)
int aciklamaUzunlugu(String? aciklama) => aciklama?.length ?? 0;

/// Kategori seçilmemişse yedek metin gösterir.
/// null kontrolünden sonra Dart değişkeni otomatik olarak String kabul eder.
String kategoriBasligi(String? kategori) {
  if (kategori == null) {
    return 'Kategori seçilmedi';
  }
  return kategori.toUpperCase();
}

/// ! (null assertion): değer null ise çalışma zamanında TypeError oluşur.
/// Bu yüzden yalnızca değerin dolu olduğu kesinse kullanılmalıdır.
String kesinKategori(String? kategori) => kategori!;

/// as ile zorla tip çevirme. Yanlış tipte TypeError fırlatır.
int intOlarakAl(Object deger) => deger as int;

/// is ile tipi güvenli biçimde kontrol eder.
String degerTuru(Object? deger) {
  if (deger is int) {
    return 'int';
  } else if (deger is double) {
    return 'double';
  } else if (deger is String) {
    return 'String';
  } else if (deger == null) {
    return 'null';
  }
  return 'diğer';
}

/// Farklı tipteki değeri hata vermeden adede çevirir; olmazsa null.
int? adedeCevir(Object? deger) {
  if (deger is int) {
    return deger;
  }
  if (deger is double) {
    return deger.toInt();
  }
  if (deger is String) {
    return int.tryParse(deger.trim());
  }
  return null;
}
