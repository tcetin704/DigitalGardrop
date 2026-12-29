// 4. HAFTA: Giris/kayit formu dogrulama kurallari
// Kurallar web projesindeki LoginViewModel ve RegisterViewModel ile aynidir.
// Her fonksiyon gecerliyse null, degilse hata mesaji dondurur
// (TextFormField.validator ile dogrudan kullanilabilir).

final RegExp _epostaDeseni = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

String? epostaDogrula(String? deger) {
  final eposta = deger?.trim() ?? '';
  if (eposta.isEmpty) {
    return 'E-posta zorunludur.';
  }
  if (eposta.length > 254 || !_epostaDeseni.hasMatch(eposta)) {
    return 'Geçerli bir e-posta giriniz.';
  }
  return null;
}

/// Giriş için: yalnızca boş olmamalı.
String? girisSifresiDogrula(String? deger) {
  if (deger == null || deger.isEmpty) {
    return 'Şifre zorunludur.';
  }
  return null;
}

/// Kayıt için: 8–128 karakter.
/// Kayıt için ASP.NET Core Identity parola kuralları.
String? kayitSifresiDogrula(String? deger) {
  final sifre = deger ?? '';

  if (sifre.isEmpty) {
    return 'Şifre zorunludur.';
  }

  if (sifre.length < 8) {
    return 'Şifre en az 8 karakter olmalıdır.';
  }

  if (sifre.length > 128) {
    return 'Şifre en fazla 128 karakter olabilir.';
  }

  if (!RegExp(r'[A-Z]').hasMatch(sifre)) {
    return 'Şifre en az bir büyük harf içermelidir.';
  }

  if (!RegExp(r'[a-z]').hasMatch(sifre)) {
    return 'Şifre en az bir küçük harf içermelidir.';
  }

  if (!RegExp(r'[0-9]').hasMatch(sifre)) {
    return 'Şifre en az bir rakam içermelidir.';
  }

  return null;
}

String? sifreTekrariDogrula(String? deger, String sifre) {
  if (deger == null || deger.isEmpty) {
    return 'Şifre tekrarı zorunludur.';
  }
  if (deger != sifre) {
    return 'Şifreler eşleşmiyor.';
  }
  return null;
}

/// Kullanıcı adı: 2–80 karakter.
String? kullaniciAdiDogrula(String? deger) {
  final ad = deger?.trim() ?? '';
  if (ad.isEmpty) {
    return 'Kullanıcı adı zorunludur.';
  }
  if (ad.length < 2 || ad.length > 80) {
    return 'Kullanıcı adı 2–80 karakter olmalıdır.';
  }
  return null;
}

// 5. HAFTA: Kiyafet formu kurallari (web ClothingItemApiRequest ile ayni)

/// Kıyafet adı: zorunlu, 3–80 karakter.
String? kiyafetAdiDogrula(String? deger) {
  final ad = deger?.trim() ?? '';
  if (ad.isEmpty) {
    return 'Kıyafet adı zorunludur.';
  }
  if (ad.length < 3 || ad.length > 80) {
    return 'Kıyafet adı 3–80 karakter olmalıdır.';
  }
  return null;
}

/// Renk: zorunlu, en fazla 30 karakter.
String? renkDogrula(String? deger) {
  final renk = deger?.trim() ?? '';
  if (renk.isEmpty) {
    return 'Renk zorunludur.';
  }
  if (renk.length > 30) {
    return 'Renk en fazla 30 karakter olabilir.';
  }
  return null;
}

/// Kategori seçilmiş olmalı.
String? kategoriDogrula(int? kategoriId) =>
    kategoriId == null ? 'Kategori seçiniz.' : null;

/// Açılır listeden (mevsim, stil) seçim yapılmış olmalı.
String? secimDogrula(String? deger, String alanAdi) =>
    (deger == null || deger.isEmpty) ? '$alanAdi zorunludur.' : null;

// 6. HAFTA: Kategori ve fotograf kurallari (web ile ayni)

/// Kategori adı: zorunlu, 2–50 karakter (ClothingCategory modeli).
String? kategoriAdiDogrula(String? deger) {
  final ad = deger?.trim() ?? '';
  if (ad.isEmpty) {
    return 'Kategori adı zorunludur.';
  }
  if (ad.length < 2 || ad.length > 50) {
    return 'Kategori adı 2–50 karakter olmalıdır.';
  }
  return null;
}

/// Web'deki LocalImageStorage sınırı: 5 MB.
const int enBuyukFotografBoyutu = 5 * 1024 * 1024;

/// Fotoğraf: JPG, JPEG, PNG veya WEBP; boş olmayan ve en fazla 5 MB.
String? fotografDogrula(String dosyaAdi, int boyut) {
  final nokta = dosyaAdi.lastIndexOf('.');
  final uzanti = nokta < 0 ? '' : dosyaAdi.substring(nokta + 1).toLowerCase();
  if (!const {'jpg', 'jpeg', 'png', 'webp'}.contains(uzanti)) {
    return 'Yalnızca JPG, PNG ve WEBP fotoğrafları yükleyebilirsin.';
  }
  if (boyut <= 0 || boyut > enBuyukFotografBoyutu) {
    return "Fotoğraf 5 MB'den küçük ve boş olmayan bir dosya olmalıdır.";
  }
  return null;
}

// 7. hafta mobil kuralları. API sözleşmesi önerisiyle birlikte güncellenir.
String? kombinAdiDogrula(String? deger) {
  final uzunluk = (deger ?? '').trim().length;
  return uzunluk < 3 || uzunluk > 80
      ? 'Kombin adı 3–80 karakter olmalı.'
      : null;
}

String? aciklamaDogrula(String? deger) => (deger ?? '').trim().length > 500
    ? 'Açıklama en fazla 500 karakter olabilir.'
    : null;

String? gonderiDogrula(String? v) {
  final s = v?.trim() ?? '';
  return s.isEmpty || s.length > 1000
      ? 'Gönderi metni 1–1000 karakter olmalı.'
      : null;
}

String? yorumDogrula(String? deger) {
  final metin = (deger ?? '').trim();
  if (metin.isEmpty) return 'Yorum boş olamaz.';
  return metin.length > 500 ? 'Yorum en fazla 500 karakter olabilir.' : null;
}

String? parcalariDogrula(Iterable<int> idler) {
  final farkli = idler.toSet();
  if (farkli.length > 30) return 'En fazla 30 kıyafet seç.';
  return farkli.length < 2 ||
          farkli.length != idler.length ||
          farkli.any((id) => id <= 0)
      ? 'En az iki farklı kıyafet seç.'
      : null;
}
