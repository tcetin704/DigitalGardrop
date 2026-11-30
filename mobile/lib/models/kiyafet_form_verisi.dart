/// 5. HAFTA: Ekleme/düzenleme isteğinin gövdesi.
///
/// Web projesindeki `ClothingItemApiRequest` ile aynı alanlar. Kategori adı
/// gönderilmez; sunucu `categoryId` ile kategoriyi kendisi bulur.
class KiyafetFormVerisi {
  const KiyafetFormVerisi({
    required this.name,
    required this.categoryId,
    required this.color,
    required this.season,
    required this.style,
    this.imageUrl,
  });

  final String name;
  final int categoryId;
  final String color;
  final String season;
  final String style;

  /// Fotoğraf yükleme bu hafta yok; düzenlemede mevcut adres korunur.
  final String? imageUrl;

  KiyafetFormVerisi copyWith({String? imageUrl}) => KiyafetFormVerisi(
    name: name,
    categoryId: categoryId,
    color: color,
    season: season,
    style: style,
    imageUrl: imageUrl,
  );

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'categoryId': categoryId,
    'color': color.trim(),
    'season': season,
    'style': style,
    'imageUrl': imageUrl,
  };
}
