import 'package:flutter/material.dart';

import '../main.dart';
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
  });

  final KiyafetRepository repository;
  final VoidCallback onCikis;

  /// null ise örnek veri modu: profil ve yönetim kullanılamaz.
  final OturumServisi? oturum;
  final YonetimServisi? yonetim;

  @override
  State<AnaKabuk> createState() => _AnaKabukState();
}

class _AnaKabukState extends State<AnaKabuk> {
  int _sekme = 0;
  HesapBilgisi? _hesap;

  @override
  void initState() {
    super.initState();
    _hesap = widget.oturum?.hesap;
    if (widget.oturum != null) {
      _hesabiYukle();
    }
  }

  /// Yönetici sekmesinin gösterilip gösterilmeyeceği için hesap bilgisi.
  /// Hata olursa profil ekranı kendi hata mesajını gösterir.
  Future<void> _hesabiYukle() async {
    try {
      final hesap = await widget.oturum!.hesapBilgisiniGetir();
      if (!mounted) return;
      setState(() => _hesap = hesap);
    } on ApiException {
      // Sessiz: profil sekmesi tekrar dene secenegi sunar.
    }
  }

  @override
  Widget build(BuildContext context) {
    final oturum = widget.oturum;
    final yonetim = widget.yonetim;
    final yonetici =
        oturum != null && yonetim != null && (_hesap?.yoneticiMi ?? false);

    final repo = widget.repository;
    final sayfalar = <Widget>[
      if (oturum != null && repo is ApiKiyafetRepository)
        StudyoSayfasi(
          servis: repo.studyo,
          ad: _hesap?.ad,
          gardirobuAc: () => setState(() => _sekme = 1),
        )
      else
        AnaSayfa(
          onGardirobaGit: () => setState(() => _sekme = 1),
          girisDugmesiniGoster: false,
        ),
      GardirobumSayfasi(
        aktif: _sekme == 1,
        repository: widget.repository,
        oturum: oturum,
        onCikis: widget.onCikis,
      ),
      ProfilSayfasi(
        oturum: oturum,
        repository: widget.repository,
        onCikis: widget.onCikis,
        onHesapGuncellendi: (hesap) => setState(() => _hesap = hesap),
      ),
      if (yonetici)
        YonetimSayfasi(yonetim: yonetim, repository: widget.repository),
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
