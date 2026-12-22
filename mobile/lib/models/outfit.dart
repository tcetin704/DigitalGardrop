import 'clothing_item.dart';
import 'json_yardimcilari.dart';

/// Bir parça yalnız kendi kombini içinde benzersizdir.
class OutfitItem {
  const OutfitItem(this.clothingItem);
  final ClothingItem clothingItem;
  int get clothingItemId => clothingItem.id;

  factory OutfitItem.fromJson(JsonNesnesi json) {
    final parca = ClothingItem.fromJson(nesneOku(json['clothingItem']));
    if (kimlikOku(json, 'clothingItemId') != parca.id) {
      throw const FormatException('Parça kimlikleri eşleşmiyor.');
    }
    return OutfitItem(parca);
  }
  JsonNesnesi toJson() => {
    'clothingItemId': clothingItemId,
    'clothingItem': clothingItem.toJson(),
  };
}

class Outfit {
  const Outfit({
    required this.id,
    required this.userId,
    required this.name,
    required this.items,
    this.description = '',
  });
  final int id, userId;
  final String name, description;
  final List<OutfitItem> items;
  List<ClothingItem> get kiyafetler =>
      items.map((e) => e.clothingItem).toList();

  factory Outfit.fromJson(JsonNesnesi json) {
    final items = listeOku(json['items'], OutfitItem.fromJson);
    if (items.isEmpty ||
        items.map((e) => e.clothingItemId).toSet().length != items.length) {
      throw const FormatException('Geçersiz kombin parçaları.');
    }
    return Outfit(
      id: kimlikOku(json, 'id'),
      userId: kimlikOku(json, 'userId'),
      name: zorunluString(json, 'name'),
      description: istegeBagliString(json, 'description') ?? '',
      items: items,
    );
  }
  JsonNesnesi toJson() => {
    'id': id,
    'userId': userId,
    'name': name,
    'description': description,
    'items': items.map((e) => e.toJson()).toList(),
  };
}
