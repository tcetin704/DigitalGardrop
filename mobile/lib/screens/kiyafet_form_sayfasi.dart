import 'package:flutter/material.dart';

import '../data/secenekler.dart';
import '../logic/form_dogrulama.dart';
import '../models/category.dart';
import '../models/clothing_item.dart';
import '../models/kiyafet_form_verisi.dart';
import '../services/api_exception.dart';
import '../services/kiyafet_repository.dart';

/// 5. HAFTA: Kıyafet ekleme ve düzenleme formu.
///
/// [kiyafet] verilirse düzenleme, verilmezse ekleme yapılır. Kayıt başarılı
/// olunca ekran `true` sonucuyla kapanır; liste ancak sunucu onayından sonra
/// yenilenir (iyimser olmayan güncelleme).
class KiyafetFormSayfasi extends StatefulWidget {
  const KiyafetFormSayfasi({
    super.key,
    required this.repository,
    this.kiyafet,
  });

  final KiyafetRepository repository;
  final ClothingItem? kiyafet;

  bool get duzenleme => kiyafet != null;

  @override
  State<KiyafetFormSayfasi> createState() => _KiyafetFormSayfasiState();
}

class _KiyafetFormSayfasiState extends State<KiyafetFormSayfasi> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _adController;
  late final TextEditingController _renkController;

  int? _kategoriId;
  String? _mevsim;
  String? _stil;

  List<Category>? _kategoriler;
  String? _kategoriHatasi;

  bool _kaydediliyor = false;
  ApiException? _kayitHatasi;

  @override
  void initState() {
    super.initState();
    final kiyafet = widget.kiyafet;
    _adController = TextEditingController(text: kiyafet?.name ?? '');
    _renkController = TextEditingController(
      text: kiyafet == null || kiyafet.color == ClothingItem.belirtilmemis
          ? ''
          : kiyafet.color,
    );
    // Listede olmayan eski degerler (or. "Belirtilmemiş") secili gelmez,
    // kullanici gecerli bir secim yapmak zorunda kalir.
    _mevsim = mevsimSecenekleri.contains(kiyafet?.season)
        ? kiyafet?.season
        : null;
    _stil = stilSecenekleri.contains(kiyafet?.style) ? kiyafet?.style : null;
    _kategorileriYukle();
  }

  @override
  void dispose() {
    _adController.dispose();
    _renkController.dispose();
    super.dispose();
  }

  Future<void> _kategorileriYukle() async {
    if (_kategoriHatasi != null) {
      setState(() => _kategoriHatasi = null);
    }
    try {
      final liste = await widget.repository.kategorileriGetir();
      if (!mounted) return;
      setState(() {
        _kategoriler = liste;
        _kategoriId = _baslangicKategorisi(liste);
      });
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() => _kategoriHatasi = hata.kullaniciMesaji);
    }
  }

  /// Düzenlemede mevcut kategoriyi id'sine, yoksa adına göre bulur.
  int? _baslangicKategorisi(List<Category> liste) {
    final kiyafet = widget.kiyafet;
    if (kiyafet == null) {
      return null;
    }
    for (final kategori in liste) {
      if (kategori.id == kiyafet.categoryId ||
          kategori.name == kiyafet.category) {
        return kategori.id;
      }
    }
    return null;
  }

  Future<void> _kaydet() async {
    setState(() => _kayitHatasi = null);
    if (_kaydediliyor || !_formKey.currentState!.validate()) {
      return;
    }

    final veri = KiyafetFormVerisi(
      name: _adController.text,
      categoryId: _kategoriId!,
      color: _renkController.text,
      season: _mevsim!,
      style: _stil!,
      // Fotograf yukleme bu hafta yok; duzenlemede mevcut fotograf korunur.
      imageUrl: widget.kiyafet?.imageUrl,
    );

    setState(() => _kaydediliyor = true);
    try {
      final kiyafet = widget.kiyafet;
      if (kiyafet == null) {
        await widget.repository.kiyafetEkle(veri);
      } else {
        await widget.repository.kiyafetGuncelle(kiyafet.id, veri);
      }
      if (!mounted) return;
      Navigator.pop(context, true);
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() => _kayitHatasi = hata);
    } catch (_) {
      if (!mounted) return;
      setState(
        () => _kayitHatasi = const ApiException(ApiHataTuru.bilinmeyen),
      );
    } finally {
      if (mounted) {
        setState(() => _kaydediliyor = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.duzenleme ? 'Kıyafeti Düzenle' : 'Kıyafet Ekle'),
        centerTitle: true,
      ),
      body: SafeArea(child: _govde()),
    );
  }

  Widget _govde() {
    final kategoriler = _kategoriler;

    if (_kategoriHatasi != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(
                'Kategoriler yüklenemedi.\n$_kategoriHatasi',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _kategorileriYukle,
                child: const Text('Tekrar dene'),
              ),
            ],
          ),
        ),
      );
    }

    if (kategoriler == null) {
      return const Center(child: CircularProgressIndicator());
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              key: const Key('formAd'),
              controller: _adController,
              maxLength: 80,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Kıyafet adı',
                prefixIcon: Icon(Icons.checkroom),
                border: OutlineInputBorder(),
              ),
              validator: kiyafetAdiDogrula,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int>(
              key: const Key('formKategori'),
              initialValue: _kategoriId,
              decoration: const InputDecoration(
                labelText: 'Kategori',
                prefixIcon: Icon(Icons.category_outlined),
                border: OutlineInputBorder(),
              ),
              items: [
                for (final kategori in kategoriler)
                  DropdownMenuItem(
                    value: kategori.id,
                    child: Text(kategori.name),
                  ),
              ],
              onChanged: (deger) => setState(() => _kategoriId = deger),
              validator: kategoriDogrula,
            ),
            const SizedBox(height: 16),
            TextFormField(
              key: const Key('formRenk'),
              controller: _renkController,
              maxLength: 30,
              textInputAction: TextInputAction.next,
              decoration: const InputDecoration(
                labelText: 'Renk',
                prefixIcon: Icon(Icons.palette_outlined),
                border: OutlineInputBorder(),
              ),
              validator: renkDogrula,
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const Key('formMevsim'),
              initialValue: _mevsim,
              decoration: const InputDecoration(
                labelText: 'Mevsim',
                prefixIcon: Icon(Icons.wb_sunny_outlined),
                border: OutlineInputBorder(),
              ),
              items: [
                for (final mevsim in mevsimSecenekleri)
                  DropdownMenuItem(value: mevsim, child: Text(mevsim)),
              ],
              onChanged: (deger) => setState(() => _mevsim = deger),
              validator: (deger) => secimDogrula(deger, 'Mevsim'),
            ),
            const SizedBox(height: 16),
            DropdownButtonFormField<String>(
              key: const Key('formStil'),
              initialValue: _stil,
              decoration: const InputDecoration(
                labelText: 'Stil',
                prefixIcon: Icon(Icons.style_outlined),
                border: OutlineInputBorder(),
              ),
              items: [
                for (final stil in stilSecenekleri)
                  DropdownMenuItem(value: stil, child: Text(stil)),
              ],
              onChanged: (deger) => setState(() => _stil = deger),
              validator: (deger) => secimDogrula(deger, 'Stil'),
            ),
            if (widget.kiyafet?.imageUrl != null) ...[
              const SizedBox(height: 12),
              Text(
                'Mevcut fotoğraf korunacak.',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
            if (_kayitHatasi != null) ...[
              const SizedBox(height: 16),
              _KayitHatasiKutusu(hata: _kayitHatasi!),
            ],
            const SizedBox(height: 24),
            FilledButton.icon(
              key: const Key('formKaydet'),
              onPressed: _kaydediliyor ? null : _kaydet,
              icon: _kaydediliyor
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(widget.duzenleme ? 'Değişiklikleri Kaydet' : 'Kaydet'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Sunucunun reddettiği kaydı açıklayan kutu (400 alan hataları dahil).
class _KayitHatasiKutusu extends StatelessWidget {
  const _KayitHatasiKutusu({required this.hata});

  final ApiException hata;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    final mesajlar = hata.tur == ApiHataTuru.dogrulama &&
            hata.dogrulamaMesajlari.isNotEmpty
        ? hata.dogrulamaMesajlari
        : [hata.kullaniciMesaji];

    return Container(
      key: const Key('formKayitHatasi'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: renkler.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Kayıt yapılamadı',
            style: TextStyle(
              color: renkler.onErrorContainer,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          for (final mesaj in mesajlar)
            Text('• $mesaj', style: TextStyle(color: renkler.onErrorContainer)),
        ],
      ),
    );
  }
}
