import 'package:flutter/material.dart';

import '../data/ornek_kiyafetler.dart';
import '../logic/gardirop_islemleri.dart';
import '../models/clothing_item.dart';
import '../services/api_exception.dart';
import '../services/kiyafet_repository.dart';
import '../widgets/kiyafet_karti.dart';
import 'gardirobum_sayfasi.dart';
import 'kiyafet_form_sayfasi.dart';

/// Detay ekranından dönerken kıyafet silindiyse verilen sonuç.
const String kiyafetSilindiSonucu = 'silindi';

/// Seçilen kıyafetin ayrıntılarını gösteren ekran.
/// 5. HAFTA: [repository] yazılabilirse düzenleme ve silme yapılabilir.
class KiyafetDetaySayfasi extends StatefulWidget {
  const KiyafetDetaySayfasi({
    super.key,
    required this.kiyafet,
    this.tumKiyafetler = ornekKiyafetler,
    this.repository,
  });

  final ClothingItem kiyafet;

  /// "Aynı renkte" önerisini bulmak için kullanılan liste.
  final List<ClothingItem> tumKiyafetler;

  /// 5. HAFTA: Düzenleme/silme için veri kaynağı.
  final KiyafetRepository? repository;

  @override
  State<KiyafetDetaySayfasi> createState() => _KiyafetDetaySayfasiState();
}

class _KiyafetDetaySayfasiState extends State<KiyafetDetaySayfasi> {
  late ClothingItem _kiyafet = widget.kiyafet;
  bool _islemde = false;

  bool get _duzenlenebilir => widget.repository?.yazilabilir ?? false;

  @override
  void initState() {
    super.initState();
    // 5. HAFTA: Detay acilinca guncel kayit sunucudan alinir
    // (GET /api/clothingitems/{id}). Bu sirada liste verisi gosterilir.
    if (_duzenlenebilir) {
      _islemde = true;
      _sunucudanYukle();
    }
  }

  Future<void> _sunucudanYukle() async {
    try {
      final guncel = await widget.repository!.kiyafetGetir(_kiyafet.id);
      if (!mounted) return;
      setState(() => _kiyafet = guncel);
    } on ApiException catch (hata) {
      if (!mounted) return;
      _mesajGoster(
        hata.tur == ApiHataTuru.bulunamadi
            ? 'Bu kıyafet artık bulunamıyor; silinmiş olabilir.'
            : 'Güncel bilgi alınamadı: ${hata.kullaniciMesaji}',
      );
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  void _gardirobaDon() {
    // Arka arkaya birden fazla detay acildiysa hepsini kapatip
    // Gardirobum ekranina (veya ilk ekrana) geri doner.
    Navigator.popUntil(
      context,
      (route) =>
          route.settings.name == GardirobumSayfasi.routeName || route.isFirst,
    );
  }

  void _mesajGoster(String mesaj) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mesaj)));
  }

  /// 5. HAFTA: Düzenleme formunu açar; kayıt başarılıysa güncel hali
  /// sunucudan yeniden alır (GET /api/clothingitems/{id}).
  Future<void> _duzenle() async {
    final repository = widget.repository!;
    final sonuc = await Navigator.push<KiyafetFormSonucu>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            KiyafetFormSayfasi(repository: repository, kiyafet: _kiyafet),
      ),
    );
    if (sonuc == null || !mounted) return;

    setState(() => _islemde = true);
    try {
      final guncel = await repository.kiyafetGetir(_kiyafet.id);
      if (!mounted) return;
      setState(() => _kiyafet = guncel);
      _mesajGoster(sonuc.mesaj);
    } on ApiException catch (hata) {
      if (!mounted) return;
      _mesajGoster(
        'Güncellendi, ancak yeniden yüklenemedi: '
        '${hata.kullaniciMesaji}',
      );
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  /// 5. HAFTA: Onay diyaloğundan sonra siler.
  Future<void> _sil() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (diyalogContext) => AlertDialog(
        title: const Text('Kıyafeti sil'),
        content: Text(
          '"${_kiyafet.name}" kalıcı olarak silinecek. Emin misin?',
        ),
        actions: [
          TextButton(
            key: const Key('silmeIptal'),
            onPressed: () => Navigator.pop(diyalogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const Key('silmeOnay'),
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(diyalogContext).colorScheme.error,
            ),
            onPressed: () => Navigator.pop(diyalogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (onay != true || !mounted) return;

    setState(() => _islemde = true);
    try {
      await widget.repository!.kiyafetSil(_kiyafet.id);
      if (!mounted) return;
      Navigator.pop(context, kiyafetSilindiSonucu);
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() => _islemde = false);
      _mesajGoster('Silinemedi: ${hata.kullaniciMesaji}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final benzer = ayniRenktekiDigerKiyafet(widget.tumKiyafetler, _kiyafet);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kıyafet Detayı'),
        centerTitle: true,
        actions: [
          if (_duzenlenebilir) ...[
            IconButton(
              key: const Key('duzenleButonu'),
              tooltip: 'Düzenle',
              icon: const Icon(Icons.edit_outlined),
              onPressed: _islemde ? null : _duzenle,
            ),
            IconButton(
              key: const Key('silButonu'),
              tooltip: 'Sil',
              icon: const Icon(Icons.delete_outline),
              onPressed: _islemde ? null : _sil,
            ),
          ],
        ],
        bottom: _islemde
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            _GorselAlani(
              imageUrl: _kiyafet.imageUrl,
              kategori: _kiyafet.category,
            ),
            const SizedBox(height: 16),

            // Uzun adlar alt satira gecer, tasma olmaz.
            Text(
              _kiyafet.name,
              style: Theme.of(context).textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: _BilgiKutusu(
                    baslik: 'Kategori',
                    deger: _kiyafet.category,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _BilgiKutusu(baslik: 'Renk', deger: _kiyafet.color),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _BilgiKutusu(baslik: 'Mevsim', deger: _kiyafet.season),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _BilgiKutusu(baslik: 'Stil', deger: _kiyafet.style),
                ),
              ],
            ),
            const SizedBox(height: 16),

            Card(
              child: ListTile(
                leading: const Icon(Icons.wb_sunny_outlined),
                title: const Text('Mevsim ipucu'),
                subtitle: Text(mevsimIpucu(_kiyafet.season)),
              ),
            ),

            // Ayni renkte baska kiyafet varsa oneri karti gosterilir.
            if (benzer != null)
              Card(
                child: ListTile(
                  leading: const Icon(Icons.palette_outlined),
                  title: Text(
                    'Aynı renkte: ${benzer.name}',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: const Text('Kombin için göz atabilirsin'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => KiyafetDetaySayfasi(
                        kiyafet: benzer,
                        tumKiyafetler: widget.tumKiyafetler,
                        repository: widget.repository,
                      ),
                    ),
                  ),
                ),
              ),

            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: _gardirobaDon,
              icon: const Icon(Icons.arrow_back),
              label: const Text('Gardıroba dön'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Görsel varsa gösterir; yoksa veya yüklenemezse kategori ikonu gösterir.
class _GorselAlani extends StatelessWidget {
  const _GorselAlani({required this.imageUrl, required this.kategori});

  final String? imageUrl;
  final String kategori;

  @override
  Widget build(BuildContext context) {
    final yedekGorunum = Container(
      height: 180,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(kategoriIkonu(kategori), size: 72),
          const SizedBox(height: 8),
          const Text('Görsel henüz eklenmedi'),
        ],
      ),
    );

    final adres = imageUrl;
    if (adres == null || adres.isEmpty) {
      return yedekGorunum;
    }

    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Image.network(
        adres,
        height: 180,
        fit: BoxFit.cover,
        loadingBuilder: (context, child, durum) => durum == null
            ? child
            : const SizedBox(
                height: 180,
                child: Center(child: CircularProgressIndicator()),
              ),
        errorBuilder: (context, error, stackTrace) => yedekGorunum,
      ),
    );
  }
}

/// Başlık + değer gösteren küçük bilgi kutusu.
class _BilgiKutusu extends StatelessWidget {
  const _BilgiKutusu({required this.baslik, required this.deger});

  final String baslik;
  final String deger;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(baslik, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(
            deger,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
        ],
      ),
    );
  }
}
