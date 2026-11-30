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
