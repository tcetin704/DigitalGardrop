import 'package:flutter/material.dart';

import '../services/kiyafet_repository.dart';
import '../services/oturum_servisi.dart';
import '../services/yonetim_servisi.dart';
import '../services/paylasim_servisi.dart';
import 'ana_kabuk.dart';
import 'giris_sayfasi.dart';

enum _KapiDurumu { giris, uygulama, ornekVeri }

/// 6. HAFTA: Uygulamanın açılış ekranını oturum durumuna göre seçer.
///
/// - Oturum yoksa giriş ekranı gösterilir.
/// - Giriş yapılınca alt menülü ana kabuk açılır.
/// - Çıkış yapılınca veya oturumun süresi dolunca (sunucu 401) tüm ekranlar
///   kapatılır ve giriş ekranına dönülür; korunan ekranlar açık kalmaz.
/// - İsteğe bağlı olarak giriş yapmadan örnek verilerle gezilebilir.
class OturumKapisi extends StatefulWidget {
  const OturumKapisi({
    super.key,
    required this.oturum,
    required this.repository,
    required this.yonetim,
    required this.paylasim,
  });

  final OturumServisi oturum;
  final KiyafetRepository repository;
  final YonetimServisi yonetim;
  final PaylasimServisi paylasim;

  @override
  State<OturumKapisi> createState() => _OturumKapisiState();
}

class _OturumKapisiState extends State<OturumKapisi> {
  late _KapiDurumu _durum = widget.oturum.girisYapildi
      ? _KapiDurumu.uygulama
      : _KapiDurumu.giris;
  String? _bilgiMesaji;

  /// Örnek veri modu için bellekte çalışan kaynak.
  final OrnekVeriRepository _ornekVeri = OrnekVeriRepository();

  @override
  void initState() {
    super.initState();
    widget.oturum.oturumSuresiDolunca(_oturumSuresiDoldu);
  }

  void _girisEkraninaDon(String mesaj) {
    // Ust uste acilmis ekranlari (detay, form, yonetim) kapat.
    Navigator.of(context).popUntil((route) => route.isFirst);
    setState(() {
      _durum = _KapiDurumu.giris;
      _bilgiMesaji = mesaj;
    });
  }

  void _oturumSuresiDoldu() {
    if (!mounted) return;
    _girisEkraninaDon('Oturumunun süresi doldu. Lütfen tekrar giriş yap.');
  }

  bool _cikiliyor = false;
  Future<void> _cikisYap() async {
    if (_cikiliyor) return;
    _cikiliyor = true;
    try {
      await widget.oturum.cikisYap();
    } finally {
      _cikiliyor = false;
    }
    if (!mounted) return;
    _girisEkraninaDon('Çıkış yapıldı.');
  }

  @override
  Widget build(BuildContext context) {
    switch (_durum) {
      case _KapiDurumu.giris:
        return GirisSayfasi(
          key: const Key('kokGirisEkrani'),
          oturum: widget.oturum,
          bilgiMesaji: _bilgiMesaji,
          onGirisBasarili: () => setState(() {
            _durum = _KapiDurumu.uygulama;
            _bilgiMesaji = null;
          }),
          onOrnekVeriyleDevam: () =>
              setState(() => _durum = _KapiDurumu.ornekVeri),
        );
      case _KapiDurumu.uygulama:
        return AnaKabuk(
          key: const ValueKey('anaKabuk'),
          repository: widget.repository,
          oturum: widget.oturum,
          yonetim: widget.yonetim,
          paylasim: widget.paylasim,
          onCikis: _cikisYap,
        );
      case _KapiDurumu.ornekVeri:
        return AnaKabuk(
          key: const ValueKey('ornekVeriKabugu'),
          repository: _ornekVeri,
          onCikis: () => _girisEkraninaDon('Örnek veri modundan çıkıldı.'),
        );
    }
  }
}
