import 'package:flutter/material.dart';

import '../models/clothing_item.dart';

/// Kategoriye göre ikon seçer. (Dart 3 switch ifadesi örneği)
IconData kategoriIkonu(String kategori) => switch (kategori) {
  'Üst Giyim' => Icons.checkroom,
  'Alt Giyim' => Icons.accessibility_new,
  'Ayakkabı' => Icons.directions_walk,
  'Dış Giyim' => Icons.dry_cleaning,
  'Aksesuar' => Icons.watch,
  _ => Icons.category,
};

/// Gardırobum listesindeki tek bir kıyafet kartı.
class KiyafetKarti extends StatelessWidget {
  const KiyafetKarti({super.key, required this.kiyafet, required this.onTap});

  final ClothingItem kiyafet;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        // 5. HAFTA: Fotografi varsa kucuk resim, yoksa veya yuklenemezse
        // kategori ikonu gosterilir.
        leading: KiyafetGorseli(kiyafet: kiyafet),
        // Uzun adlar tek satirda "..." ile kisaltilir.
        title: Text(kiyafet.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(
          '${kiyafet.category} • ${kiyafet.color} • ${kiyafet.season}',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: const Icon(Icons.chevron_right),
        onTap: onTap,
      ),
    );
  }
}

/// Liste kartındaki küçük fotoğraf veya kategori ikonu.
class KiyafetGorseli extends StatelessWidget {
  const KiyafetGorseli({super.key, required this.kiyafet});

  final ClothingItem kiyafet;

  @override
  Widget build(BuildContext context) {
    final ikon = CircleAvatar(child: Icon(kategoriIkonu(kiyafet.category)));
    final adres = kiyafet.imageUrl;
    if (adres == null || adres.isEmpty) {
      return ikon;
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.network(
        adres,
        key: const Key('kartGorseli'),
        width: 48,
        cacheWidth: (48 * MediaQuery.devicePixelRatioOf(context)).ceil(),
        excludeFromSemantics: true,
        height: 48,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, durum) => durum == null
            ? child
            : const SizedBox.square(
                dimension: 48,
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              ),
        errorBuilder: (context, error, stackTrace) => ikon,
      ),
    );
  }
}
