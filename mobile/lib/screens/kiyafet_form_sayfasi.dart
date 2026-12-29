import 'package:flutter/material.dart';

import '../data/secenekler.dart';
import '../logic/form_dogrulama.dart';
import '../models/category.dart';
import '../models/clothing_item.dart';
import '../models/kiyafet_form_verisi.dart';
import '../services/api_exception.dart';
import '../services/fotograf_secici.dart';
import '../services/kiyafet_repository.dart';

/// Form başarıyla kaydedildiğinde dönen sonuç.
class KiyafetFormSonucu {
  const KiyafetFormSonucu({required this.mesaj});

  /// Kullanıcıya gösterilecek mesaj (ör. "Kıyafet eklendi.").
  final String mesaj;
}

/// 5. HAFTA: Kıyafet ekleme ve düzenleme formu.
///
/// [kiyafet] verilirse düzenleme, verilmezse ekleme yapılır. Kayıt başarılı
/// olunca ekran [KiyafetFormSonucu] ile kapanır; liste ancak sunucu
/// onayından sonra yenilenir (iyimser olmayan güncelleme).
/// 6. HAFTA: Kaynak destekliyorsa fotoğraf seçilip kayıttan sonra yüklenir.
class KiyafetFormSayfasi extends StatefulWidget {
  const KiyafetFormSayfasi({
    super.key,
    required this.repository,
    this.kiyafet,
    this.fotografSecici = galeridenFotografSec,
  });

  final KiyafetRepository repository;
  final ClothingItem? kiyafet;

  /// 6. HAFTA: Galeriden fotoğraf seçme (testlerde sahtesi verilir).
  final FotografSecici fotografSecici;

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
  bool _seciliyor = false;
  ApiException? _kayitHatasi;

  SecilenFotograf? _secilenFotograf;
  String? _fotografHatasi;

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

  /// 6. HAFTA: Galeriden fotoğraf seçer ve web kurallarına göre doğrular.
  Future<void> _fotografSec() async {
    if (_seciliyor || _kaydediliyor) return;
    setState(() => _seciliyor = true);
    try {
      final fotograf = await widget.fotografSecici();
      if (fotograf == null || !mounted) return;
      final hata = fotografDogrula(fotograf.ad, fotograf.baytlar.length);
      setState(() {
        _fotografHatasi = hata;
        _secilenFotograf = hata == null ? fotograf : null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _fotografHatasi = 'Fotoğraf seçilemedi.');
    } finally {
      if (mounted) setState(() => _seciliyor = false);
    }
  }

  Future<void> _kaydet() async {
    setState(() => _kayitHatasi = null);
    if (_seciliyor || _kaydediliyor || !_formKey.currentState!.validate()) {
      return;
    }

    final veri = KiyafetFormVerisi(
      name: _adController.text,
      categoryId: _kategoriId!,
      color: _renkController.text,
      season: _mevsim!,
      style: _stil!,
      // Yeni fotoğraf başarıyla yüklenene kadar mevcut adresi koru.
      imageUrl: widget.kiyafet?.imageUrl,
    );

    setState(() => _kaydediliyor = true);
    try {
      final mevcut = widget.kiyafet;
      final int id;
      if (mevcut == null) {
        id = (await widget.repository.kiyafetEkle(veri)).id;
      } else {
        await widget.repository.kiyafetGuncelle(mevcut.id, veri);
        id = mevcut.id;
      }
      var mesaj = mevcut == null ? 'Kıyafet eklendi.' : 'Kıyafet güncellendi.';

      // 6. HAFTA: Kayit sunucuda olustuktan sonra fotograf yuklenir.
      final fotograf = _secilenFotograf;
      if (fotograf != null) {
        try {
          await widget.repository.fotografYukle(
            id,
            fotograf.baytlar,
            fotograf.ad,
          );
        } on ApiException catch (hata) {
          mesaj =
              'Kıyafet kaydedildi ancak fotoğraf yüklenemedi: '
              '${hata.kullaniciMesaji}';
        }
      }

      if (!mounted) return;
      Navigator.pop(context, KiyafetFormSonucu(mesaj: mesaj));
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() => _kayitHatasi = hata);
    } catch (_) {
      if (!mounted) return;
      setState(() => _kayitHatasi = const ApiException(ApiHataTuru.bilinmeyen));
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

    // 6. HAFTA: Sunucuda henuz kategori yoksa form acilmaz.
    if (kategoriler.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            key: const Key('formKategoriYok'),
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.category_outlined, size: 48),
              const SizedBox(height: 12),
              const Text(
                'Henüz kategori tanımlanmamış.\n'
                'Kıyafet eklemek için bir yöneticinin önce kategori '
                'eklemesi gerekir.',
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

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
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
            if (widget.repository.fotografYuklenebilir) ...[
              const SizedBox(height: 16),
              _FotografAlani(
                secilen: _secilenFotograf,
                mevcutAdres: widget.kiyafet?.imageUrl,
                hata: _fotografHatasi,
                onSec: _seciliyor || _kaydediliyor ? null : _fotografSec,
              ),
            ] else if (widget.kiyafet?.imageUrl != null) ...[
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
              onPressed: _seciliyor || _kaydediliyor ? null : _kaydet,
              icon: _kaydediliyor
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(
                widget.duzenleme ? 'Değişiklikleri Kaydet' : 'Kaydet',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 6. HAFTA: Fotoğraf önizlemesi ve seçme düğmesi.
class _FotografAlani extends StatelessWidget {
  const _FotografAlani({
    required this.secilen,
    required this.mevcutAdres,
    required this.hata,
    required this.onSec,
  });

  final SecilenFotograf? secilen;
  final String? mevcutAdres;
  final String? hata;
  final VoidCallback? onSec;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final yedek = Container(
      width: 72,
      height: 72,
      color: tema.colorScheme.surfaceContainerHighest,
      child: const Icon(Icons.image_outlined),
    );

    final Widget onizleme;
    final secilenFotograf = secilen;
    final adres = mevcutAdres;
    if (secilenFotograf != null) {
      onizleme = Image.memory(
        secilenFotograf.baytlar,
        key: const Key('formFotografOnizleme'),
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => yedek,
      );
    } else if (adres != null && adres.isNotEmpty) {
      onizleme = Image.network(
        adres,
        width: 72,
        height: 72,
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => yedek,
      );
    } else {
      onizleme = yedek;
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: onizleme),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OutlinedButton.icon(
                key: const Key('formFotografSec'),
                onPressed: onSec,
                icon: const Icon(Icons.photo_library_outlined),
                label: Text(
                  secilenFotograf == null
                      ? 'Fotoğraf seç'
                      : 'Başka fotoğraf seç',
                ),
              ),
              const SizedBox(height: 4),
              Text(
                secilenFotograf != null
                    ? 'Seçildi: ${secilenFotograf.ad} (kaydedince yüklenir)'
                    : 'JPG, PNG veya WEBP, en fazla 5 MB',
                style: tema.textTheme.bodySmall,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              if (hata != null)
                Text(
                  hata!,
                  key: const Key('formFotografHatasi'),
                  style: tema.textTheme.bodySmall?.copyWith(
                    color: tema.colorScheme.error,
                  ),
                ),
            ],
          ),
        ),
      ],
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
    final mesajlar =
        hata.tur == ApiHataTuru.dogrulama && hata.dogrulamaMesajlari.isNotEmpty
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
