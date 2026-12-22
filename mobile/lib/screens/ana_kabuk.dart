import 'package:flutter/material.dart';

import '../main.dart';
import '../models/clothing_item.dart';
import '../services/paylasim_servisi.dart';
import '../services/kombin_repository.dart';
import '../services/sosyal_repository.dart';
import 'kombin_sayfasi.dart';
import 'sosyal_akis_sayfasi.dart';
import '../models/hesap_bilgisi.dart';
import '../services/api_exception.dart';
import '../services/kiyafet_repository.dart';
import '../services/oturum_servisi.dart';
import '../services/yonetim_servisi.dart';
import 'gardirobum_sayfasi.dart';
import 'profil_sayfasi.dart';
import 'studyo_sayfasi.dart';
import 'yonetim_sayfasi.dart';

/// 6. HAFTA: Giriş sonrası ana ekran; Material 3 NavigationBar ile sekmeler.
///
/// Ana Sayfa, Gardırobum ve Profil herkese; Yönetim sekmesi yalnızca
/// sunucunun Admin olarak bildirdiği hesaplara gösterilir. Yönetim işlemleri
/// sunucuda da rol kontrolünden geçer (yetkisiz istek 403 alır).
class AnaKabuk extends StatefulWidget {
  const AnaKabuk({
    super.key,
    required this.repository,
    required this.onCikis,
    this.oturum,
    this.yonetim,
    this.paylasim,
  });

  final KiyafetRepository repository;
  final VoidCallback onCikis;

  /// null ise örnek veri modu: profil ve yönetim kullanılamaz.
  final OturumServisi? oturum;
  final YonetimServisi? yonetim;
  final PaylasimServisi? paylasim;

  @override
  State<AnaKabuk> createState() => _AnaKabukState();
}

class _AnaKabukState extends State<AnaKabuk> {
  int _sekme = 0;
  HesapBilgisi? _hesap;
  List<ClothingItem>? _liste;
  KombinRepository? _taslak;
  ApiException? _hesapHatasi;

  Widget _islemler(SosyalRepository? sosyal) {
    final hesap = _hesap;
    if (widget.oturum != null && hesap == null) {
      if (_hesapHatasi == null) return const LinearProgressIndicator();
      return Column(
        children: [
          Text(_hesapHatasi!.kullaniciMesaji),
          TextButton(onPressed: _hesabiYukle, child: const Text('Tekrar dene')),
        ],
      );
    }
    final id = hesap?.id ?? 0;
    if (_taslak?.kullaniciId != id) {
      _taslak = KombinRepository(widget.repository, id, null);
    }
    final sayi = _liste
        ?.where((k) => hesap?.yoneticiMi != true || k.userId == id)
        .length;
    return Column(
      children: [
        if (hesap != null && sayi != null)
          ListTile(
            leading: const Icon(Icons.checkroom),
            title: Text('Gardırobunda $sayi kıyafet var'),
            subtitle: const Text('Kategori ve mevsim özeti profilde'),
          ),
        if (sosyal != null) ...[
          Card(
            child: ListTile(
              leading: const Icon(Icons.layers_outlined),
              title: const Text('Kombinlerim'),
              subtitle: const Text('Oluştur, düzenle ve paylaş'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => KombinSayfasi(
                    repository: KombinRepository(
                      widget.repository,
                      id,
                      widget.paylasim,
                    ),
                    sosyal: sosyal,
                  ),
                ),
              ),
            ),
          ),
          Card(
            child: ListTile(
              leading: const Icon(Icons.dynamic_feed_outlined),
              title: const Text('Sosyal akış'),
              subtitle: const Text('Gönderiler, beğeniler ve yorumlar'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => SosyalAkisSayfasi(sosyal: sosyal),
                ),
              ),
            ),
          ),
        ],
        Card(
          child: ListTile(
            leading: const Icon(Icons.phone_android),
            title: const Text('Kombin taslakları'),
            subtitle: const Text('Yalnızca bu oturumda • Paylaşılmaz'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => KombinSayfasi(repository: _taslak!),
              ),
            ),
          ),
        ),
      ],
    );
  }

  @override
  void initState() {
    super.initState();
    _hesap = widget.oturum?.hesap;
    if (widget.oturum != null) {
      _hesabiYukle();
    }
  }

  /// Yönetici sekmesinin gösterilip gösterilmeyeceği için hesap bilgisi.
  /// Hesap henüz alınamadıysa ana sayfada tekrar deneme seçeneği gösterilir.
  Future<void> _hesabiYukle() async {
    if (_hesapHatasi != null) setState(() => _hesapHatasi = null);
    try {
      final hesap = await widget.oturum!.hesapBilgisiniGetir();
      if (!mounted) return;
      setState(() => _hesap = hesap);
    } on ApiException catch (hata) {
      if (mounted) setState(() => _hesapHatasi = hata);
    }
  }

  @override
  Widget build(BuildContext context) {
    final oturum = widget.oturum;
    final yonetim = widget.yonetim;
    final yonetici =
        oturum != null && yonetim != null && (_hesap?.yoneticiMi ?? false);

    final repo = widget.repository;
    final studyo = oturum != null && repo is ApiKiyafetRepository;
    final sosyal = widget.paylasim != null && _hesap != null
        ? SosyalRepository(widget.paylasim!, _hesap!)
        : null;
    final sayfalar = <Widget>[
      AnaSayfa(
        onGardirobaGit: () => setState(() => _sekme = 1),
        girisDugmesiniGoster: false,
        hesapAdi: _hesap?.ad,
        oturumAcik: oturum != null,
        islemler: _islemler(sosyal),
      ),
      GardirobumSayfasi(
        onListeGuncellendi: (liste) => setState(() => _liste = liste),
        aktif: _sekme == 1,
        repository: widget.repository,
        oturum: oturum,
        onCikis: widget.onCikis,
      ),
      if (_sekme != 2)
        const SizedBox.shrink()
      else
        ProfilSayfasi(
          oturum: oturum,
          repository: widget.repository,
          onCikis: widget.onCikis,
          onHesapGuncellendi: (hesap) => setState(() => _hesap = hesap),
        ),
      if (studyo)
        StudyoSayfasi(
          servis: repo.studyo,
          ad: _hesap?.ad,
          gardirobuAc: () => setState(() => _sekme = 1),
        ),
      if (yonetici)
        YonetimSayfasi(
          sosyal: sosyal,
          yonetim: yonetim,
          repository: widget.repository,
        ),
    ];

    // Yonetici sekmesi kaybolursa (or. baska hesap) gecerli sekmeye don.
    final secili = _sekme < sayfalar.length ? _sekme : 0;

    return Scaffold(
      body: IndexedStack(index: secili, children: sayfalar),
      bottomNavigationBar: NavigationBar(
        key: const Key('altMenu'),
        selectedIndex: secili,
        onDestinationSelected: (indeks) => setState(() => _sekme = indeks),
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Ana Sayfa',
          ),
          const NavigationDestination(
            icon: Icon(Icons.checkroom_outlined),
            selectedIcon: Icon(Icons.checkroom),
            label: 'Gardırop',
          ),
          const NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'Profil',
          ),
          if (studyo)
            const NavigationDestination(
              icon: Icon(Icons.auto_awesome_outlined),
              selectedIcon: Icon(Icons.auto_awesome),
              label: 'Stüdyo',
            ),
          if (yonetici)
            const NavigationDestination(
              icon: Icon(Icons.admin_panel_settings_outlined),
              selectedIcon: Icon(Icons.admin_panel_settings),
              label: 'Yönetim',
            ),
        ],
      ),
    );
  }
}
