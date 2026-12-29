import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../widgets/ios_gecisi.dart';

import '../logic/form_dogrulama.dart';
import '../services/sosyal_repository.dart';
import 'sosyal_akis_sayfasi.dart';
import '../models/category.dart';
import '../models/clothing_item.dart';
import '../services/api_exception.dart';
import '../services/kiyafet_repository.dart';
import '../services/yonetim_servisi.dart';
import '../widgets/kiyafet_karti.dart';
import 'kiyafet_detay_sayfasi.dart';

/// Hata türüne göre yönetim ekranlarında gösterilecek mesaj.
String _yonetimHataMesaji(ApiException hata) {
  if (hata.tur == ApiHataTuru.dogrulama && hata.dogrulamaMesajlari.isNotEmpty) {
    return hata.dogrulamaMesajlari.join('\n');
  }
  if (hata.tur == ApiHataTuru.bulunamadi) {
    return 'Kayıt bulunamadı veya sunucu bu özelliği desteklemiyor.';
  }
  return hata.kullaniciMesaji;
}

/// 6. HAFTA: Yönetici menüsü. Yalnızca Admin hesaplarında görünür.
class YonetimSayfasi extends StatelessWidget {
  const YonetimSayfasi({
    super.key,
    required this.yonetim,
    this.sosyal,
    required this.repository,
  });

  final YonetimServisi yonetim;
  final SosyalRepository? sosyal;
  final KiyafetRepository repository;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Yönetim'), centerTitle: true),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: ListTile(
              key: const Key('kategoriYonetimiKarti'),
              leading: const Icon(Icons.category_outlined),
              title: const Text('Kategori yönetimi'),
              subtitle: const Text('Kategori ekle, adını değiştir veya sil'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => KategoriYonetimiSayfasi(yonetim: yonetim),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              key: const Key('icerikYonetimiKarti'),
              leading: const Icon(Icons.inventory_2_outlined),
              title: const Text('İçerik yönetimi'),
              subtitle: const Text('Tüm kullanıcıların kıyafetleri'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => IcerikYonetimiSayfasi(repository: repository),
                ),
              ),
            ),
          ),
          if (sosyal?.hesap.yoneticiMi == true)
            Card(
              child: ListTile(
                leading: const Icon(Icons.shield_outlined),
                title: const Text('Akış moderasyonu'),
                subtitle: const Text('Gönderileri ve yorumları incele'),
                trailing: const Icon(Icons.chevron_right),
                onTap: defaultTargetPlatform == TargetPlatform.iOS
                    ? () => iosGecisi(
                        context,
                        () => sosyal!.servis.api.iosEkrani('/SocialModeration'),
                      )
                    : () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => SosyalAkisSayfasi(
                            sosyal: sosyal!,
                            moderasyon: true,
                          ),
                        ),
                      ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            'Bu bölüm yalnızca yönetici hesaplarında görünür. Yetkiler '
            'sunucuda da kontrol edilir; yetkisiz istekler reddedilir (403).',
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}

/// 6. HAFTA: Kategori ekleme, yeniden adlandırma ve silme.
class KategoriYonetimiSayfasi extends StatefulWidget {
  const KategoriYonetimiSayfasi({super.key, required this.yonetim});

  final YonetimServisi yonetim;

  @override
  State<KategoriYonetimiSayfasi> createState() =>
      _KategoriYonetimiSayfasiState();
}

class _KategoriYonetimiSayfasiState extends State<KategoriYonetimiSayfasi> {
  List<Category>? _kategoriler;
  ApiException? _hata;
  bool _islemde = false;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final liste = await widget.yonetim.kategorileriGetir();
      if (!mounted) return;
      setState(() {
        _kategoriler = liste;
        _hata = null;
      });
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() => _hata = hata);
    }
  }

  void _mesaj(String metin) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(metin)));
  }

  /// Sunucu işlemini çalıştırır, sonucu bildirir ve listeyi yeniler.
  Future<void> _islem(
    Future<void> Function() islem,
    String basariMesaji,
  ) async {
    setState(() => _islemde = true);
    try {
      await islem();
      if (!mounted) return;
      _mesaj(basariMesaji);
      await _yukle();
    } on ApiException catch (hata) {
      if (!mounted) return;
      _mesaj(_yonetimHataMesaji(hata));
    } finally {
      if (mounted) setState(() => _islemde = false);
    }
  }

  Future<void> _ekle() async {
    final ad = await showDialog<String>(
      context: context,
      builder: (_) => const _KategoriAdiDiyalogu(baslik: 'Kategori ekle'),
    );
    if (ad == null) return;
    await _islem(() => widget.yonetim.kategoriEkle(ad), 'Kategori eklendi.');
  }

  Future<void> _duzenle(Category kategori) async {
    final ad = await showDialog<String>(
      context: context,
      builder: (_) => _KategoriAdiDiyalogu(
        baslik: 'Kategoriyi yeniden adlandır',
        ilkDeger: kategori.name,
      ),
    );
    if (ad == null || ad.trim() == kategori.name) return;
    await _islem(
      () => widget.yonetim.kategoriGuncelle(kategori.id, ad),
      'Kategori güncellendi.',
    );
  }

  Future<void> _sil(Category kategori) async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (diyalogContext) => AlertDialog(
        title: const Text('Kategoriyi sil'),
        content: Text('"${kategori.name}" silinecek. Emin misin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(diyalogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const Key('kategoriSilOnay'),
            onPressed: () => Navigator.pop(diyalogContext, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (onay != true) return;
    await _islem(
      () => widget.yonetim.kategoriSil(kategori.id),
      'Kategori silindi.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final kategoriler = _kategoriler;
    final hata = _hata;

    Widget govde;
    if (hata != null && kategoriler == null) {
      govde = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(_yonetimHataMesaji(hata), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _yukle, child: const Text('Tekrar dene')),
            ],
          ),
        ),
      );
    } else if (kategoriler == null) {
      govde = const Center(child: CircularProgressIndicator());
    } else {
      govde = ListView.builder(
        padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
        itemCount: kategoriler.length,
        itemBuilder: (context, index) {
          final kategori = kategoriler[index];
          return Card(
            child: ListTile(
              title: Text(kategori.name),
              subtitle: Text('${kategori.kiyafetSayisi ?? 0} kıyafet'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    key: Key('kategoriDuzenle${kategori.id}'),
                    tooltip: 'Yeniden adlandır',
                    icon: const Icon(Icons.edit_outlined),
                    onPressed: _islemde ? null : () => _duzenle(kategori),
                  ),
                  IconButton(
                    key: Key('kategoriSil${kategori.id}'),
                    tooltip: 'Sil',
                    icon: const Icon(Icons.delete_outline),
                    onPressed: _islemde ? null : () => _sil(kategori),
                  ),
                ],
              ),
            ),
          );
        },
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text('Kategori Yönetimi'),
        centerTitle: true,
        bottom: _islemde
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: SafeArea(child: govde),
      floatingActionButton: kategoriler == null
          ? null
          : FloatingActionButton.extended(
              key: const Key('kategoriEkleButonu'),
              onPressed: _islemde ? null : _ekle,
              icon: const Icon(Icons.add),
              label: const Text('Kategori Ekle'),
            ),
    );
  }
}

/// Kategori adı soran diyalog; doğrulama web kurallarıyla aynı (2–50).
class _KategoriAdiDiyalogu extends StatefulWidget {
  const _KategoriAdiDiyalogu({required this.baslik, this.ilkDeger = ''});

  final String baslik;
  final String ilkDeger;

  @override
  State<_KategoriAdiDiyalogu> createState() => _KategoriAdiDiyaloguState();
}

class _KategoriAdiDiyaloguState extends State<_KategoriAdiDiyalogu> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _controller = TextEditingController(
    text: widget.ilkDeger,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _kaydet() {
    if (_formKey.currentState!.validate()) {
      Navigator.pop(context, _controller.text.trim());
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.baslik),
      content: Form(
        key: _formKey,
        child: TextFormField(
          key: const Key('kategoriAdiAlani'),
          controller: _controller,
          autofocus: true,
          maxLength: 50,
          decoration: const InputDecoration(labelText: 'Kategori adı'),
          validator: kategoriAdiDogrula,
          onFieldSubmitted: (_) => _kaydet(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          key: const Key('kategoriAdiKaydet'),
          onPressed: _kaydet,
          child: const Text('Kaydet'),
        ),
      ],
    );
  }
}

/// 6. HAFTA: Tüm kullanıcıların kıyafetleri (Admin, sunucu tüm kayıtları
/// döndürür). Silme yetkisi sunucuda kontrol edilir.
class IcerikYonetimiSayfasi extends StatefulWidget {
  const IcerikYonetimiSayfasi({super.key, required this.repository});

  final KiyafetRepository repository;

  @override
  State<IcerikYonetimiSayfasi> createState() => _IcerikYonetimiSayfasiState();
}

class _IcerikYonetimiSayfasiState extends State<IcerikYonetimiSayfasi> {
  List<ClothingItem>? _kiyafetler;
  ApiException? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    try {
      final liste = await widget.repository.kiyafetleriGetir();
      if (!mounted) return;
      setState(() {
        _kiyafetler = liste;
        _hata = null;
      });
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() => _hata = hata);
    }
  }

  Future<void> _detayaGit(ClothingItem kiyafet) async {
    final sonuc = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => KiyafetDetaySayfasi(
          kiyafet: kiyafet,
          tumKiyafetler: _kiyafetler ?? const [],
          repository: widget.repository,
        ),
      ),
    );
    if (!mounted) return;
    if (sonuc == kiyafetSilindiSonucu) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(const SnackBar(content: Text('Kıyafet silindi.')));
    }
    await _yukle();
  }

  @override
  Widget build(BuildContext context) {
    final kiyafetler = _kiyafetler;
    final hata = _hata;

    Widget govde;
    if (hata != null && kiyafetler == null) {
      govde = Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_yonetimHataMesaji(hata), textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(onPressed: _yukle, child: const Text('Tekrar dene')),
            ],
          ),
        ),
      );
    } else if (kiyafetler == null) {
      govde = const Center(child: CircularProgressIndicator());
    } else if (kiyafetler.isEmpty) {
      govde = const Center(child: Text('Hiç kıyafet yok.'));
    } else {
      govde = RefreshIndicator(
        onRefresh: _yukle,
        child: ListView.builder(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(12),
          itemCount: kiyafetler.length,
          itemBuilder: (context, index) {
            final kiyafet = kiyafetler[index];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.only(left: 8, top: 4),
                  child: Text(
                    kiyafet.userId == null
                        ? 'Sahibi yok'
                        : 'Kullanıcı #${kiyafet.userId}',
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                ),
                KiyafetKarti(
                  kiyafet: kiyafet,
                  onTap: () => _detayaGit(kiyafet),
                ),
              ],
            );
          },
        ),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('İçerik Yönetimi'), centerTitle: true),
      body: SafeArea(child: govde),
    );
  }
}
