// 1. HAFTA: DartPad ilk program (https://dartpad.dev)
// Bu dosyanin icerigi DartPad'e yapistirilip "Run" ile calistirilir.
// ignore_for_file: avoid_print

/*
  Cok satirli yorum ornegi:
  - main() programin baslangic noktasidir.
  - void, fonksiyonun deger dondurmedigini belirtir.
  - print() konsola bir satir yazar.
  C#'taki Main metoduna benzer; farki Dart'ta sinif icinde
  tanimlanmasi gerekmemesi ve Console.WriteLine yerine print kullanilmasidir.
*/

void main() {
  // Tek satirli yorum: ders notundaki "Merhaba Dunya" ornegi.
  print('Merhaba Dünya!');

  // Birden fazla satir ureten ornek, gardirop temasiyla uyarlandi.
  print('Dijital Gardırop uygulamasına hoş geldin.');
  print('Bugünkü kombin önerisi:');
  print('- Üst: Siyah Basic Tişört');
  print('- Alt: Mavi Kot Pantolon');
  print('- Ayakkabı: Beyaz Spor Ayakkabı');

  // Ifadeler yukaridan asagiya sirayla calisir.
  selamla('Can');
  selamla('Taha');
}

void selamla(String ad) {
  print('Merhaba $ad, gardırobunda 3 kıyafet var.');
}

/*
  Beklenen cikti:
  Merhaba Dünya!
  Dijital Gardırop uygulamasına hoş geldin.
  Bugünkü kombin önerisi:
  - Üst: Siyah Basic Tişört
  - Alt: Mavi Kot Pantolon
  - Ayakkabı: Beyaz Spor Ayakkabı
  Merhaba Can, gardırobunda 3 kıyafet var.
  Merhaba Taha, gardırobunda 3 kıyafet var.
*/
