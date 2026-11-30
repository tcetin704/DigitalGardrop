import 'package:flutter_test/flutter_test.dart';
import 'package:digital_gardrop_mobile/hafta2_dart_temelleri.dart';

// 2. HAFTA: Tip donusumleri, null safety ve sinir durumu testleri.

void main() {
  group('num tipi', () {
    test('int ve double değerler birlikte toplanır', () {
      expect(toplamPuan([5, 4.5, 3]), 12.5);
      expect(toplamPuan([1, 2]), isA<int>());
      expect(toplamPuan([]), 0);
    });
  });

  group('tip dönüşümleri', () {
    test('int.parse ve double.parse geçerli metni çevirir', () {
      expect(adetCoz(' 3 '), 3);
      expect(fiyatCoz('249.90'), 249.90);
      expect(fiyatCoz('249,90'), 249.90);
    });

    test('toString / toStringAsFixed metin üretir', () {
      expect(3.toString(), '3');
      expect(fiyatMetni(199.9), '199.90 TL');
    });

    test('başarısız dönüşüm FormatException fırlatır', () {
      expect(() => adetCoz('üç'), throwsFormatException);
      expect(() => adetCoz(''), throwsFormatException);
      expect(() => fiyatCoz('fiyat yok'), throwsFormatException);
    });

    test('tryParse başarısız dönüşümde null döndürür', () {
      expect(guvenliAdetCoz('üç'), isNull);
      expect(guvenliAdetCoz('12'), 12);
      expect(guvenliAdetCoz('üç') ?? 0, 0);
    });
  });

  group('null safety operatörleri', () {
    test('?. null değerde hata vermeden null döndürür', () {
      expect(gorselDosyaAdi(null), isNull);
      expect(gorselDosyaAdi('/uploads/clothing/1/tisort.jpg'), 'tisort.jpg');
    });

    test('?. ve ?? birlikte yedek değer verir', () {
      expect(aciklamaUzunlugu(null), 0);
      expect(aciklamaUzunlugu('Pamuklu'), 7);
    });

    test('null kontrolü sonrası değer güvenle kullanılır', () {
      expect(kategoriBasligi(null), 'Kategori seçilmedi');
      expect(kategoriBasligi('Ayakkabı'), 'AYAKKABI');
    });

    test('! dolu değerde çalışır, null değerde TypeError fırlatır', () {
      expect(kesinKategori('Aksesuar'), 'Aksesuar');
      expect(() => kesinKategori(null), throwsA(isA<TypeError>()));
    });
  });

  group('tip uyuşmazlığı', () {
    test('as ile yanlış tipe çevirme TypeError fırlatır', () {
      expect(intOlarakAl(5), 5);
      expect(() => intOlarakAl('3'), throwsA(isA<TypeError>()));
    });

    test('is ile tip güvenli biçimde kontrol edilir', () {
      expect(degerTuru(3), 'int');
      expect(degerTuru(3.5), 'double');
      expect(degerTuru('3'), 'String');
      expect(degerTuru(null), 'null');
      expect(degerTuru(true), 'diğer');
    });

    test('adedeCevir farklı tipleri hata vermeden çevirir', () {
      expect(adedeCevir(3), 3);
      expect(adedeCevir(3.9), 3);
      expect(adedeCevir(' 7 '), 7);
      expect(adedeCevir('yedi'), isNull);
      expect(adedeCevir(null), isNull);
    });
  });
}
