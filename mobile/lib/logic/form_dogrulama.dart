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
