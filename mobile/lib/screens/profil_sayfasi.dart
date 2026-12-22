import 'package:flutter/material.dart';

import '../logic/gardirop_islemleri.dart';
import '../models/clothing_item.dart';
import '../models/hesap_bilgisi.dart';
import '../services/api_exception.dart';
import '../services/kiyafet_repository.dart';
import '../services/oturum_servisi.dart';

/// 6. HAFTA: Profil ekranı: hesap bilgileri ve gardırop özeti.
class ProfilSayfasi extends StatefulWidget {
  const ProfilSayfasi({
    super.key,
    required this.oturum,
    required this.repository,
    required this.onCikis,
    this.onHesapGuncellendi,
  });

  /// null ise örnek veri modu.
  final OturumServisi? oturum;
  final KiyafetRepository repository;
  final VoidCallback onCikis;
  final ValueChanged<HesapBilgisi>? onHesapGuncellendi;

  @override
  State<ProfilSayfasi> createState() => _ProfilSayfasiState();
}

class _ProfilSayfasiState extends State<ProfilSayfasi> {
  HesapBilgisi? _hesap;
  List<ClothingItem> _kiyafetler = const [];
  bool _yukleniyor = true;
  ApiException? _hata;

  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle() async {
    if (!_yukleniyor) {
      setState(() {
        _yukleniyor = true;
        _hata = null;
      });
    }
    try {
      final oturum = widget.oturum;
      final hesap = oturum == null ? null : await oturum.hesapBilgisiniGetir();
      final kiyafetler = await widget.repository.kiyafetleriGetir();
      if (!mounted) return;
      setState(() {
        _hesap = hesap;
        _kiyafetler = hesap?.yoneticiMi == true
            ? kiyafetler.where((k) => k.userId == hesap!.id).toList()
            : kiyafetler;
        _yukleniyor = false;
      });
      if (hesap != null) {
        widget.onHesapGuncellendi?.call(hesap);
      }
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() {
        _hata = hata;
        _yukleniyor = false;
      });
    }
  }

  Future<void> _cikisOnayi() async {
    final onay = await showDialog<bool>(
      context: context,
      builder: (diyalogContext) => AlertDialog(
        title: const Text('Çıkış yap'),
        content: const Text('Oturumun kapatılacak. Emin misin?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(diyalogContext, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            key: const Key('cikisOnay'),
            onPressed: () => Navigator.pop(diyalogContext, true),
            child: const Text('Çıkış yap'),
          ),
        ],
      ),
    );
    if (mounted && onay == true) {
      widget.onCikis();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Profil'),
        centerTitle: true,
        actions: [
          if (widget.oturum != null)
            IconButton(
              key: const Key('cikisYapButonu'),
              tooltip: 'Çıkış yap',
              icon: const Icon(Icons.logout),
              onPressed: _cikisOnayi,
            ),
          IconButton(
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
            onPressed: _yukleniyor ? null : _yukle,
          ),
        ],
      ),
      body: SafeArea(child: _govde()),
    );
  }

  Widget _govde() {
    if (_yukleniyor) {
      return const Center(child: CircularProgressIndicator());
    }
    final hata = _hata;
    if (hata != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, size: 48),
              const SizedBox(height: 12),
              Text(
                'Profil yüklenemedi.\n${hata.kullaniciMesaji}',
                key: const Key('profilHatasi'),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              FilledButton(onPressed: _yukle, child: const Text('Tekrar dene')),
            ],
          ),
        ),
      );
    }

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _HesapKarti(hesap: _hesap),
        const SizedBox(height: 16),
        _GardiropOzeti(kiyafetler: _kiyafetler),
        const SizedBox(height: 24),
        if (widget.oturum == null)
          FilledButton.icon(
            key: const Key('profilGirisButonu'),
            onPressed: widget.onCikis,
            icon: const Icon(Icons.login),
            label: const Text('Giriş ekranına dön'),
          ),
      ],
    );
  }
}

class _HesapKarti extends StatelessWidget {
  const _HesapKarti({required this.hesap});

  /// null ise örnek veri modu.
  final HesapBilgisi? hesap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final bilgi = hesap;

    if (bilgi == null) {
      return const Card(
        child: ListTile(
          leading: CircleAvatar(child: Icon(Icons.visibility_outlined)),
          title: Text('Örnek veri modu'),
          subtitle: Text(
            'Giriş yapmadan geziyorsun. Değişiklikler kaydedilmez.',
          ),
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            CircleAvatar(
              radius: 32,
              child: Text(bilgi.basHarfler, style: tema.textTheme.titleLarge),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    bilgi.ad,
                    style: tema.textTheme.titleLarge,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    bilgi.eposta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 8),
                  Chip(
                    key: const Key('rolEtiketi'),
                    avatar: Icon(
                      bilgi.yoneticiMi
                          ? Icons.admin_panel_settings
                          : Icons.person,
                      size: 18,
                    ),
                    label: Text(bilgi.yoneticiMi ? 'Yönetici' : 'Kullanıcı'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GardiropOzeti extends StatelessWidget {
  const _GardiropOzeti({required this.kiyafetler});

  final List<ClothingItem> kiyafetler;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final kategoriler = alanaGoreSay(kiyafetler, (k) => k.category);
    final mevsimler = alanaGoreSay(kiyafetler, (k) => k.season);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Gardırop özeti', style: tema.textTheme.titleMedium),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _Sayac(
                    key: const Key('ozetToplam'),
                    deger: kiyafetler.length,
                    etiket: 'Kıyafet',
                  ),
                ),
                Expanded(
                  child: _Sayac(deger: kategoriler.length, etiket: 'Kategori'),
                ),
                Expanded(
                  child: _Sayac(
                    deger: farkliRenkler(kiyafetler).length,
                    etiket: 'Renk',
                  ),
                ),
              ],
            ),
            if (kiyafetler.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 12),
                child: Text('Henüz kıyafet eklemedin.'),
              )
            else ...[
              const Divider(height: 24),
              Text('Kategorilere göre', style: tema.textTheme.labelLarge),
              for (final giris in kategoriler.entries)
                _OzetSatiri(ad: giris.key, sayi: giris.value),
              const SizedBox(height: 12),
              Text('Mevsimlere göre', style: tema.textTheme.labelLarge),
              for (final giris in mevsimler.entries)
                _OzetSatiri(ad: giris.key, sayi: giris.value),
            ],
          ],
        ),
      ),
    );
  }
}

class _Sayac extends StatelessWidget {
  const _Sayac({super.key, required this.deger, required this.etiket});

  final int deger;
  final String etiket;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      children: [
        Text('$deger', style: tema.textTheme.headlineSmall),
        Text(etiket, style: tema.textTheme.bodySmall),
      ],
    );
  }
}

class _OzetSatiri extends StatelessWidget {
  const _OzetSatiri({required this.ad, required this.sayi});

  final String ad;
  final int sayi;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(
            child: Text(ad, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          Text('$sayi'),
        ],
      ),
    );
  }
}
