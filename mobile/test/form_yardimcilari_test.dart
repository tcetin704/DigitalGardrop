import 'package:flutter_test/flutter_test.dart';
import 'package:digital_gardrop_mobile/logic/form_dogrulama.dart';
import 'package:digital_gardrop_mobile/services/form_yardimcilari.dart';

// 4. HAFTA: Cerez/antiforgery yardimcilari ve form dogrulama testleri.

void main() {
  group('antiforgeryTokeniBul', () {
    test('ASP.NET Core formundaki gizli alanı bulur', () {
      const html =
          '<form action="/Account/Login" method="post">'
          '<input name="__RequestVerificationToken" type="hidden" '
          'value="CfDJ8Abc-_123" /></form>';
      expect(antiforgeryTokeniBul(html), 'CfDJ8Abc-_123');
    });

    test('alan sırası farklı olsa da bulur', () {
      const html =
          '<input type="hidden" value="xyz" '
          'name="__RequestVerificationToken">';
      expect(antiforgeryTokeniBul(html), 'xyz');
    });

    test('alan yoksa veya boşsa null döner', () {
      expect(antiforgeryTokeniBul('<p>Giriş</p>'), isNull);
      expect(
        antiforgeryTokeniBul(
          '<input name="__RequestVerificationToken" value="" />',
        ),
        isNull,
      );
    });
  });

  group('Set-Cookie ayrıştırma', () {
    test('birleşik başlık, tarihteki virgüle rağmen doğru bölünür', () {
      final parcalar = setCookieBasliklariniAyir(
        'a=1; path=/; httponly, '
        'b=2; expires=Thu, 01 Jan 2099 00:00:00 GMT; path=/, '
        'c=3',
      );
      expect(parcalar, hasLength(3));
      expect(parcalar[1], startsWith('b=2'));
    });

    test('çerez adı ve değeri okunur', () {
      final cerez = cerezAyristir('DigitalGardrop.Identity=CfDJ8=x; path=/');
      expect(cerez?.key, 'DigitalGardrop.Identity');
      expect(cerez?.value, 'CfDJ8=x');
      expect(cerezAyristir('bozuk'), isNull);
    });

    test('silme talimatları tanınır', () {
      expect(cerezSilinsinMi('a=; path=/'), isTrue);
      expect(
        cerezSilinsinMi('a=x; expires=Thu, 01 Jan 1970 00:00:00 GMT'),
        isTrue,
      );
      expect(cerezSilinsinMi('a=x; path=/'), isFalse);
    });
  });

  group('form doğrulama (web ViewModel kurallarıyla aynı)', () {
    test('e-posta', () {
      expect(epostaDogrula(''), 'E-posta zorunludur.');
      expect(epostaDogrula('can'), 'Geçerli bir e-posta giriniz.');
      expect(epostaDogrula('can@ornek'), 'Geçerli bir e-posta giriniz.');
      expect(epostaDogrula(' can@ornek.com '), isNull);
    });

    test('giriş şifresi yalnızca boş olmamalı', () {
      expect(girisSifresiDogrula(''), 'Şifre zorunludur.');
      expect(girisSifresiDogrula('1'), isNull);
    });

    test('Kayıt şifresi Identity kurallarına uygun olmalı', () {
      // Geçerli parolalar
      expect(kayitSifresiDogrula('Test1234'), isNull);
      expect(kayitSifresiDogrula('Abcdefg1'), isNull);

      // Geçersiz parolalar
      expect(kayitSifresiDogrula(''), isNotNull);
      expect(kayitSifresiDogrula('Ab1'), isNotNull);
      expect(kayitSifresiDogrula('abcdefgh1'), isNotNull);
      expect(kayitSifresiDogrula('ABCDEFGH1'), isNotNull);
      expect(kayitSifresiDogrula('Abcdefgh'), isNotNull);
      expect(kayitSifresiDogrula('12345678'), isNotNull);
      expect(kayitSifresiDogrula('Ab1${'a' * 126}'), isNotNull);
    });

    test('şifre tekrarı eşleşmeli', () {
      expect(sifreTekrariDogrula('', 'abc'), 'Şifre tekrarı zorunludur.');
      expect(sifreTekrariDogrula('abd', 'abc'), 'Şifreler eşleşmiyor.');
      expect(sifreTekrariDogrula('abc', 'abc'), isNull);
    });

    test('kullanıcı adı 2–80 karakter', () {
      expect(kullaniciAdiDogrula(' '), 'Kullanıcı adı zorunludur.');
      expect(kullaniciAdiDogrula('C'), isNotNull);
      expect(kullaniciAdiDogrula('Can'), isNull);
      expect(kullaniciAdiDogrula('a' * 81), isNotNull);
    });
  });

  group('kıyafet formu doğrulama (5. hafta, web ile aynı)', () {
    test('kıyafet adı 3–80 karakter', () {
      expect(kiyafetAdiDogrula(''), 'Kıyafet adı zorunludur.');
      expect(kiyafetAdiDogrula('ab'), 'Kıyafet adı 3–80 karakter olmalıdır.');
      expect(kiyafetAdiDogrula('a' * 81), isNotNull);
      expect(kiyafetAdiDogrula(' Kot '), isNull);
    });

    test('renk zorunlu, en fazla 30 karakter', () {
      expect(renkDogrula(null), 'Renk zorunludur.');
      expect(renkDogrula('a' * 31), 'Renk en fazla 30 karakter olabilir.');
      expect(renkDogrula('Lacivert'), isNull);
    });

    test('kategori ve açılır liste seçimleri', () {
      expect(kategoriDogrula(null), 'Kategori seçiniz.');
      expect(kategoriDogrula(3), isNull);
      expect(secimDogrula(null, 'Mevsim'), 'Mevsim zorunludur.');
      expect(secimDogrula('Yaz', 'Mevsim'), isNull);
    });
  });
}
