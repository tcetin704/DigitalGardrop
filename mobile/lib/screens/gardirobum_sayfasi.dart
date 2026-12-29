import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;

import '../widgets/ios_gecisi.dart';
import '../services/studyo_servisi.dart';

import '../data/ornek_kiyafetler.dart';
import '../logic/gardirop_islemleri.dart';
import '../models/clothing_item.dart';
import '../services/api_exception.dart';
import '../services/kiyafet_repository.dart';
import '../services/oturum_servisi.dart';
import '../widgets/kiyafet_karti.dart';
import 'giris_sayfasi.dart';
import 'kiyafet_form_sayfasi.dart';
import 'kiyafet_detay_sayfasi.dart';

/// Ekranın hangi durumda olduğunu belirtir.
enum _YuklemeDurumu { yukleniyor, hazir, hata }

/// Gardırobum ekranı: veriyi yükler, arama ve kategori filtresi uygular.
class GardirobumSayfasi extends StatefulWidget {
  const GardirobumSayfasi({
    super.key,
    this.repository,
    this.onListeGuncellendi,
    this.oturum,
    this.onCikis,
    this.aktif = true,
  });

  /// Ana sayfadan Navigator.pushNamed ile açılırken kullanılan rota adı.
  static const String routeName = '/gardirobum';

  /// Veri kaynağı. Verilmezse Web API kullanılır.
  /// (Testlerde sahte veya yerel kaynak verilebilir.)
  final KiyafetRepository? repository;
  final ValueChanged<List<ClothingItem>>? onListeGuncellendi;

  /// 4. HAFTA: Giriş/çıkış işlemleri. null ise giriş düğmeleri gösterilmez.
  final OturumServisi? oturum;

  /// 6. HAFTA: Verilirse çıkış düğmesi uygulamanın genel çıkış akışını
  /// (giriş ekranına dönüş) çalıştırır.
  final VoidCallback? onCikis;
  final bool aktif;

  @override
  State<GardirobumSayfasi> createState() => _GardirobumSayfasiState();
}

class _GardirobumSayfasiState extends State<GardirobumSayfasi>
    with WidgetsBindingObserver {
  final TextEditingController _aramaController = TextEditingController();

  late KiyafetRepository _repository;
  late bool _repositoryBizim;

  _YuklemeDurumu _durum = _YuklemeDurumu.yukleniyor;
  List<ClothingItem> _kiyafetler = const [];
  ApiException? _hata;
  String _kaynakAdi = '';

  String _arama = '';
  String _secilenKategori = tumKategoriler;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _repositoryBizim = widget.repository == null;
    _repository = widget.repository ?? ApiKiyafetRepository();
    _kiyafetleriYukle();
  }

  @override
  void didUpdateWidget(GardirobumSayfasi oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.aktif &&
        !oldWidget.aktif &&
        _repository is ApiKiyafetRepository) {
      _kiyafetleriYukle(sessiz: true);
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed &&
        widget.aktif &&
        _repository is ApiKiyafetRepository) {
      _kiyafetleriYukle(sessiz: true);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _aramaController.dispose();
    // Kaynagi bu ekran olusturduysa baglantiyi da bu ekran kapatir.
    if (_repositoryBizim) {
      _repository.kapat();
    }
    super.dispose();
  }

  // 4. HAFTA: Yukleme -> basari / hata akisi
  // 5. HAFTA: [sessiz] yenilemede liste ekranda kalir; hata olursa yalnizca
  // mesaj gosterilir (ekleme/duzenleme/silme sonrasi ve asagi cekince).
  Future<void>? _istek;
  Future<void> _kiyafetleriYukle({bool sessiz = false}) =>
      _istek ??= _listeyiAl(sessiz: sessiz).whenComplete(() => _istek = null);

  Future<void> _listeyiAl({required bool sessiz}) async {
    if (sessiz && _durum == _YuklemeDurumu.hazir) {
      try {
        final liste = await _repository.kiyafetleriGetir();
        if (!mounted) return;
        setState(() => _kiyafetler = liste);
        if (_repository == widget.repository) {
          widget.onListeGuncellendi?.call(liste);
        }
      } on ApiException catch (hata) {
        if (!mounted) return;
        _mesajGoster('Liste yenilenemedi: ${hata.kullaniciMesaji}');
      }
      return;
    }

    // initState'ten ilk cagrida durum zaten "yukleniyor"dur.
    if (_durum != _YuklemeDurumu.yukleniyor) {
      setState(() {
        _durum = _YuklemeDurumu.yukleniyor;
        _hata = null;
      });
    }

    try {
      final liste = await _repository.kiyafetleriGetir();
      if (!mounted) return;
      setState(() {
        _kiyafetler = liste;
        _kaynakAdi = _repository.kaynakAdi;
        _durum = _YuklemeDurumu.hazir;
      });
      if (_repository == widget.repository) {
        widget.onListeGuncellendi?.call(liste);
      }
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() {
        _hata = hata;
        _durum = _YuklemeDurumu.hata;
      });
    } catch (hata) {
      if (!mounted) return;
      setState(() {
        _hata = ApiException(ApiHataTuru.bilinmeyen, ayrinti: hata.toString());
        _durum = _YuklemeDurumu.hata;
      });
    }
  }

  /// API'ye ulaşılamadığında demo için yerel örnek verilere geçer.
  void _ornekVeriyleDevamEt() {
    if (_repositoryBizim) {
      _repository.kapat();
    }
    setState(() {
      _repository = OrnekVeriRepository();
      _repositoryBizim = true;
    });
    _kiyafetleriYukle();
  }

  /// 401 (giriş gerekli) hatasında giriş ekranını açar; başarılı girişte
  /// kıyafetleri yeniden yükler.
  Future<void> _girisSayfasinaGit() async {
    final oturum = widget.oturum;
    if (oturum == null) return;

    final girisYapildi = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => GirisSayfasi(oturum: oturum)),
    );
    if (girisYapildi == true && mounted) {
      _kiyafetleriYukle();
    }
  }

  Future<void> _cikisYap() async {
    final genelCikis = widget.onCikis;
    if (genelCikis != null) {
      genelCikis();
      return;
    }
    await widget.oturum?.cikisYap();
    if (!mounted) return;
    _kiyafetleriYukle();
  }

  void _aramayiTemizle() {
    _aramaController.clear();
    setState(() => _arama = '');
  }

  void _mesajGoster(String mesaj) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(mesaj)));
  }

  /// 5. HAFTA: Detaydan dönünce liste sunucudan yeniden alınır
  /// (düzenleme veya silme yapılmış olabilir).
  Future<void> _detayaGit(ClothingItem kiyafet) async {
    final sonuc = await Navigator.push<String>(
      context,
      MaterialPageRoute(
        builder: (_) => KiyafetDetaySayfasi(
          kiyafet: kiyafet,
          tumKiyafetler: _kiyafetler,
          repository: _repository,
        ),
      ),
    );
    if (!mounted) return;
    if (sonuc == kiyafetSilindiSonucu) {
      _mesajGoster('Kıyafet silindi.');
    }
    if (_repository.yazilabilir) {
      await _kiyafetleriYukle(sessiz: true);
    }
  }

  /// 5. HAFTA: Ekleme formunu açar; kayıt başarılıysa listeyi yeniler.
  Future<void> _kiyafetEkle() async {
    final sonuc = await Navigator.push<KiyafetFormSonucu>(
      context,
      MaterialPageRoute(
        builder: (_) => KiyafetFormSayfasi(repository: _repository),
      ),
    );
    if (sonuc == null || !mounted) return;
    _mesajGoster(sonuc.mesaj);
    await _kiyafetleriYukle(sessiz: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Gardırobum'),
        centerTitle: true,
        actions: [
          if (defaultTargetPlatform == TargetPlatform.iOS &&
              (widget.oturum?.girisYapildi ?? false) &&
              _repository is ApiKiyafetRepository)
            IconButton(
              tooltip: 'Gelişmiş kıyafet ekle',
              icon: const Icon(Icons.auto_fix_high),
              onPressed: () async {
                final servis = (_repository as ApiKiyafetRepository).studyo;
                await iosGecisi(
                  context,
                  () => servis.webAc('/ClothingItems/Create'),
                );
                if (mounted) await _kiyafetleriYukle(sessiz: true);
              },
            ),
          if (widget.oturum?.girisYapildi ?? false)
            IconButton(
              key: const Key('cikisButonu'),
              tooltip: 'Çıkış yap',
              icon: const Icon(Icons.logout),
              onPressed: _durum == _YuklemeDurumu.yukleniyor ? null : _cikisYap,
            ),
          IconButton(
            key: const Key('yenileButonu'),
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: _durum == _YuklemeDurumu.yukleniyor
                ? null
                : _kiyafetleriYukle,
          ),
        ],
      ),
      body: SafeArea(child: _govde()),
      floatingActionButton:
          _durum == _YuklemeDurumu.hazir && _repository.yazilabilir
          ? FloatingActionButton.extended(
              key: const Key('ekleButonu'),
              onPressed: _kiyafetEkle,
              icon: const Icon(Icons.add),
              label: const Text('Kıyafet Ekle'),
            )
          : null,
    );
  }

  Widget _govde() {
    switch (_durum) {
      case _YuklemeDurumu.yukleniyor:
        return const _YukleniyorGorunumu();
      case _YuklemeDurumu.hata:
        return _HataGorunumu(
          hata: _hata!,
          tekrarDene: _kiyafetleriYukle,
          girisYap: _hata!.girisGerekli && widget.oturum != null
              ? _girisSayfasinaGit
              : null,
          ornekVeriyleDevamEt: _repository is OrnekVeriRepository
              ? null
              : _ornekVeriyleDevamEt,
        );
      case _YuklemeDurumu.hazir:
        return _listeGorunumu();
    }
  }

  Widget _listeGorunumu() {
    final sonuclar = kiyafetleriFiltrele(
      _kiyafetler,
      arama: _arama,
      kategori: _secilenKategori,
    );
    final kategoriSecenekleri = [
      tumKategoriler,
      ...filtreKategorileri(_kiyafetler, kategoriler),
    ];
    final renkSayisi = farkliRenkler(_kiyafetler).length;

    return Column(
      children: [
        // ARAMA ALANI
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: TextField(
            key: const Key('aramaAlani'),
            controller: _aramaController,
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Ad veya renge göre ara (ör. siyah)',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _arama.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Aramayı temizle',
                      icon: const Icon(Icons.clear),
                      onPressed: _aramayiTemizle,
                    ),
              border: const OutlineInputBorder(),
            ),
            onChanged: (deger) => setState(() => _arama = deger),
          ),
        ),

        // KATEGORI FILTRESI
        SizedBox(
          height: 56,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            children: [
              for (final kategori in kategoriSecenekleri)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: ChoiceChip(
                    label: Text(
                      '$kategori '
                      '(${kategoridekiKiyafetSayisi(_kiyafetler, kategori)})',
                    ),
                    selected: _secilenKategori == kategori,
                    onSelected: (_) =>
                        setState(() => _secilenKategori = kategori),
                  ),
                ),
            ],
          ),
        ),

        // SONUC SAYISI VE VERI KAYNAGI
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  '${sonuclar.length} / ${_kiyafetler.length} kıyafet • '
                  '$renkSayisi farklı renk',
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              Text(
                _kaynakAdi,
                key: const Key('veriKaynagi'),
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(fontStyle: FontStyle.italic),
              ),
            ],
          ),
        ),

        // LISTE VEYA BOS SONUC (5. HAFTA: asagi cekerek yenileme)
        Expanded(
          child: RefreshIndicator(
            onRefresh: () => _kiyafetleriYukle(sessiz: true),
            child: sonuclar.isEmpty
                ? LayoutBuilder(
                    builder: (context, alan) => ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: [
                        SizedBox(
                          height: alan.maxHeight,
                          child: _BosSonuc(
                            mesaj: bosSonucMesaji(
                              arama: _arama,
                              kategori: _secilenKategori,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    physics: const AlwaysScrollableScrollPhysics(),
                    // Alttaki bosluk: "Kiyafet Ekle" dugmesi son karti ortmesin.
                    padding: const EdgeInsets.fromLTRB(12, 12, 12, 88),
                    itemCount: sonuclar.length,
                    itemBuilder: (context, index) {
                      final kiyafet = sonuclar[index];
                      return KiyafetKarti(
                        kiyafet: kiyafet,
                        onTap: () => _detayaGit(kiyafet),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}

/// Veri yüklenirken gösterilen görünüm.
class _YukleniyorGorunumu extends StatelessWidget {
  const _YukleniyorGorunumu();

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(),
          SizedBox(height: 16),
          Text('Kıyafetler yükleniyor...'),
        ],
      ),
    );
  }
}

/// Yükleme başarısız olduğunda gösterilen görünüm.
class _HataGorunumu extends StatelessWidget {
  const _HataGorunumu({
    required this.hata,
    required this.tekrarDene,
    required this.girisYap,
    required this.ornekVeriyleDevamEt,
  });

  final ApiException hata;
  final VoidCallback tekrarDene;

  /// null değilse "Giriş yap" düğmesi gösterilir (401 durumunda).
  final VoidCallback? girisYap;

  /// null ise "örnek verilerle devam et" düğmesi gösterilmez.
  final VoidCallback? ornekVeriyleDevamEt;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              hata.girisGerekli
                  ? Icons.lock_outline
                  : hata.baglantiHatasiMi
                  ? Icons.wifi_off
                  : Icons.error_outline,
              size: 64,
              color: renkler.error,
            ),
            const SizedBox(height: 12),
            Text(
              'Kıyafetler yüklenemedi',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            Text(
              hata.kullaniciMesaji,
              key: const Key('hataMesaji'),
              textAlign: TextAlign.center,
            ),
            if (hata.ayrinti != null) ...[
              const SizedBox(height: 8),
              Text(
                hata.ayrinti!,
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: renkler.outline),
              ),
            ],
            const SizedBox(height: 20),
            if (girisYap != null) ...[
              FilledButton.icon(
                key: const Key('girisYapButonu'),
                onPressed: girisYap,
                icon: const Icon(Icons.login),
                label: const Text('Giriş yap'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('tekrarDeneButonu'),
                onPressed: tekrarDene,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            ] else
              FilledButton.icon(
                key: const Key('tekrarDeneButonu'),
                onPressed: tekrarDene,
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar dene'),
              ),
            if (ornekVeriyleDevamEt != null)
              TextButton(
                key: const Key('ornekVeriButonu'),
                onPressed: ornekVeriyleDevamEt,
                child: const Text('Örnek verilerle devam et'),
              ),
          ],
        ),
      ),
    );
  }
}

/// Filtre sonucu boş olduğunda gösterilen bilgilendirme alanı.
class _BosSonuc extends StatelessWidget {
  const _BosSonuc({required this.mesaj});

  final String mesaj;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 64,
              color: Theme.of(context).colorScheme.outline,
            ),
            const SizedBox(height: 12),
            Text(mesaj, textAlign: TextAlign.center),
          ],
        ),
      ),
    );
  }
}
