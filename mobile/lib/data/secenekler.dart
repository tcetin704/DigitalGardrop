import '../models/category.dart';

// 5. HAFTA: Kiyafet formundaki secenekler.
// Degerler web projesindeki form ve veritabani tohum verisiyle aynidir.

/// Web projesinin veritabanına tohum verisi olarak eklenen kategoriler
/// (ApplicationDbContext, HasData). Backend'de /api/categories uç noktası
/// olmadığında form bu listeyi kullanır.
const List<Category> varsayilanKategoriler = [
  Category(id: 1, name: 'Üst Giyim'),
  Category(id: 2, name: 'Alt Giyim'),
  Category(id: 3, name: 'Ayakkabı'),
  Category(id: 4, name: 'Dış Giyim'),
  Category(id: 5, name: 'Aksesuar'),
];

/// Web formundaki mevsim seçenekleri (Views/ClothingItems/Create.cshtml).
const List<String> mevsimSecenekleri = [
  'İlkbahar',
  'Yaz',
  'Sonbahar',
  'Kış',
  'Dört Mevsim',
];

/// Web formundaki stil seçenekleri.
const List<String> stilSecenekleri = ['Günlük', 'Spor', 'Klasik', 'Resmi'];
