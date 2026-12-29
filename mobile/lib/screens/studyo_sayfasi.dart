import 'dart:async';

import 'deneme_profili_sayfasi.dart';

import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../widgets/ios_gecisi.dart';

import '../models/clothing_item.dart';
import '../services/api_exception.dart';
import '../services/fotograf_secici.dart';
import '../services/studyo_servisi.dart';

String _hata(Object e) => e is ApiException && e.durumKodu == 429
    ? 'İstek sınırına ulaştın. Biraz bekleyip tekrar dene.'
    : e is ApiException
    ? e.kullaniciMesaji
    : 'İşlem tamamlanamadı. Tekrar deneyebilirsin.';

class StudyoSayfasi extends StatelessWidget {
  const StudyoSayfasi({
    super.key,
    required this.servis,
    required this.gardirobuAc,
    this.ad,
  });
  final StudyoServisi servis;
  final VoidCallback gardirobuAc;
  final String? ad;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Stüdyo')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          ad == null ? 'Gardırobuna hoş geldin!' : 'Merhaba, $ad!',
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 16),
        _kart(
          context,
          Icons.auto_awesome,
          'Stil asistanı',
          'Gardırobundan öneri al',
          () => _ac(context, _Sohbet(servis)),
        ),
        _kart(
          context,
          Icons.checkroom,
          'Kombinlerim',
          'Kombinlerini görüntüle ve oluştur',
          () => _ac(context, _Kombinler(servis)),
        ),
        _kart(
          context,
          Icons.photo_camera_outlined,
          'Sanal deneme',
          'Kendi fotoğrafında kıyafetlerini dene',
          () => _ac(context, _Denemeler(servis)),
        ),
        if (defaultTargetPlatform == TargetPlatform.iOS) ...[
          _kart(
            context,
            Icons.view_in_ar,
            'Sanal Podyumum',
            'Sonuçları incele, Meshy ile 3D model oluştur veya indir',
            () => iosGecisi(context, () => servis.webAc('/TryOn/Podium')),
          ),
          _kart(
            context,
            Icons.auto_fix_high,
            'Gelişmiş kıyafet ekle',
            'Ürün fotoğrafı, üzerimdeki parça veya internetten görsel',
            () async {
              if (await iosGecisi(
                    context,
                    () => servis.webAc('/ClothingItems/Create'),
                  ) &&
                  context.mounted) {
                gardirobuAc();
              }
            },
          ),
          _kart(
            context,
            Icons.collections_outlined,
            'Birden fazla kıyafet',
            'Tek fotoğraftan 2–4 ürünü ayrı kaydet',
            () async {
              if (await iosGecisi(
                    context,
                    () => servis.webAc('/ClothingItems/CreateBatch'),
                  ) &&
                  context.mounted) {
                gardirobuAc();
              }
            },
          ),
        ],
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: gardirobuAc,
          icon: const Icon(Icons.checkroom),
          label: const Text('Gardırobumu Aç'),
        ),
      ],
    ),
  );
  void _ac(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  Widget _kart(
    BuildContext context,
    IconData icon,
    String baslik,
    String alt,
    VoidCallback tikla,
  ) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.all(16),
      leading: Icon(icon, size: 30),
      title: Text(baslik),
      subtitle: Text(alt),
      trailing: const Icon(Icons.chevron_right),
      onTap: tikla,
    ),
  );
}

class _Parca extends StatelessWidget {
  const _Parca(this.p);
  final ClothingItem p;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (p.imageUrl != null)
        Image.network(
          p.imageUrl!,
          width: 52,
          height: 52,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const SizedBox(
            width: 52,
            child: Icon(Icons.broken_image_outlined),
          ),
        )
      else
        const SizedBox(width: 52, child: Icon(Icons.checkroom)),
      const SizedBox(width: 8),
      Expanded(child: Text(p.name)),
    ],
  );
}

Future<String?> _adAl(BuildContext context) async {
  String ad = '';
  final form = GlobalKey<FormState>();
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Kombin adı'),
      content: Form(
        key: form,
        child: TextFormField(
          validator: (v) =>
              (v ?? '').trim().length < 3 ? 'En az 3 karakter gir.' : null,
          autofocus: true,
          maxLength: 80,
          onChanged: (s) => ad = s,
          decoration: const InputDecoration(hintText: 'Örneğin hafta sonu'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () {
            if (form.currentState!.validate()) {
              Navigator.pop(context, ad.trim());
            }
          },
          child: const Text('Kaydet'),
        ),
      ],
    ),
  );
}

class _Kombinler extends StatefulWidget {
  const _Kombinler(this.servis);
  final StudyoServisi servis;
  @override
  State<_Kombinler> createState() => _KombinlerState();
}

class _KombinlerState extends State<_Kombinler> {
  late Future<List<Secim>> liste = widget.servis.kombinler();
  bool busy = false;
  void yenile() => setState(() => liste = widget.servis.kombinler());
  Future<void> ekle() async {
    setState(() => busy = true);
    try {
      final katalog = await widget.servis.katalog();
      if (!mounted) return;
      final secilen = <int>{};
      final ids = await showDialog<List<int>>(
        context: context,
        builder: (context) => StatefulBuilder(
          builder: (context, setSecim) => AlertDialog(
            title: const Text('En az iki parça seç'),
            content: SizedBox(
              width: 420,
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final s in katalog.giysiler)
                    CheckboxListTile(
                      value: secilen.contains(s.id),
                      title: _Parca(s.parcalar.first),
                      onChanged: (v) => setSecim(() {
                        if (v == true) {
                          secilen.add(s.id);
                        } else {
                          secilen.remove(s.id);
                        }
                      }),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Vazgeç'),
              ),
              FilledButton(
                onPressed: secilen.length < 2 || secilen.length > 30
                    ? null
                    : () => Navigator.pop(context, secilen.toList()),
                child: const Text('Devam'),
              ),
            ],
          ),
        ),
      );
      if (!mounted || ids == null) return;
      final ad = await _adAl(context);
      if (ad == null) return;
      await widget.servis.kaydet(ad, ids);
      if (mounted) yenile();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(_hata(e))));
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Kombinlerim'),
      actions: [IconButton(onPressed: yenile, icon: const Icon(Icons.refresh))],
    ),
    floatingActionButton: FloatingActionButton.extended(
      onPressed: busy ? null : ekle,
      icon: const Icon(Icons.add),
      label: const Text('Kombin oluştur'),
    ),
    body: FutureBuilder<List<Secim>>(
      future: liste,
      builder: (context, snap) {
        if (snap.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_hata(snap.error!)),
                TextButton(onPressed: yenile, child: const Text('Tekrar dene')),
              ],
            ),
          );
        }
        if (!snap.hasData) {
          return const Center(child: CircularProgressIndicator());
        }
        return RefreshIndicator(
          onRefresh: () async {
            yenile();
            await liste;
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 88),
            children: [
              if (snap.data!.isEmpty)
                const Text('Henüz kombin yok. İlk kombinini oluştur.'),
              for (final s in snap.data!)
                Card(
                  child: ExpansionTile(
                    title: Text(s.ad),
                    subtitle: Text('${s.parcalar.length} parça'),
                    children: [
                      for (final p in s.parcalar)
                        Padding(
                          padding: const EdgeInsets.all(8),
                          child: _Parca(p),
                        ),
                    ],
                  ),
                ),
            ],
          ),
        );
      },
    ),
  );
}

class _Denemeler extends StatefulWidget {
  const _Denemeler(this.servis, {this.ilkSecim});
  final String? ilkSecim;
  final StudyoServisi servis;
  @override
  State<_Denemeler> createState() => _DenemelerState();
}

class _DenemelerState extends State<_Denemeler> {
  bool profiliKullan = false, aktif = true, tekrarYukle = false;
  late final AppLifecycleListener yasam;
  Future<void> profilAc() async {
    if (busy) return;
    setState(() {
      busy = true;
      onay = false;
    });
    final sonuc = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => DenemeProfiliSayfasi(widget.servis)),
    );
    if (!mounted) return;
    setState(() {
      busy = false;
      if (sonuc != null) {
        profiliKullan = sonuc;
        foto = null;
      }
    });
    if (sonuc != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(sonuc ? 'Profil kaydedildi.' : 'Profil silindi.'),
        ),
      );
      await yukle();
    }
  }

  Katalog? katalog;
  List<Deneme> liste = [];
  String? secim, hata;
  SecilenFotograf? foto;
  bool onay = false, busy = false, loading = true, fetching = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    secim = widget.ilkSecim;
    yukle();
    yasam = AppLifecycleListener(
      onHide: () => aktif = false,
      onResume: () {
        aktif = true;
        if (mounted && !busy) yukle();
      },
    );
    timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (aktif && !busy && hata == null && liste.any((e) => e.bekliyor)) {
        yukle(katalogDa: false);
      }
    });
  }

  @override
  void dispose() {
    yasam.dispose();
    timer?.cancel();
    super.dispose();
  }

  Future<void> yukle({bool katalogDa = true}) async {
    if (!mounted) return;
    if (fetching) {
      tekrarYukle = tekrarYukle || katalogDa;
      return;
    }
    setState(() => fetching = true);
    try {
      final k = katalogDa ? await widget.servis.katalog() : katalog;
      final d = await widget.servis.denemeler();
      if (mounted) {
        setState(() {
          if (katalogDa) {
            if (k?.profilli != true) profiliKullan = false;
            onay = false;
          }
          katalog = k;
          liste = d;
          hata = null;
          loading = false;
          if (![
            ...k?.giysiler ?? <Secim>[],
            ...k?.kombinler ?? <Secim>[],
          ].any((s) => s.anahtar == secim && s.uygun)) {
            if (secim != null) {
              hata = tumNeden(k, secim!);
            }
            secim = null;
          }
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          hata = _hata(e);
          loading = false;
        });
      }
    } finally {
      if (mounted) setState(() => fetching = false);
      if (mounted && tekrarYukle) {
        tekrarYukle = false;
        unawaited(yukle());
      }
    }
  }

  String tumNeden(Katalog? k, String anahtar) {
    final kayit = [
      ...?k?.giysiler,
      ...?k?.kombinler,
    ].where((s) => s.anahtar == anahtar).firstOrNull;
    return kayit?.uygunsuzluk ??
        'Seçim artık kullanılamıyor. Başka bir parça seç.';
  }

  Future<void> fotograf() async {
    try {
      if (busy) return;
      setState(() => busy = true);
      final f = await galeridenFotografSec();
      if (!mounted || f == null) return;
      setState(() {
        foto = f.baytlar.length <= 5242880 ? f : null;
        onay = false;
        hata = foto == null ? 'Fotoğraf 5 MB sınırını aşıyor.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> baslat(Secim s) async {
    final f = foto;
    if ((!profiliKullan && f == null) ||
        !onay ||
        busy ||
        fetching ||
        katalog?.bagli != true) {
      return;
    }
    setState(() => busy = true);
    try {
      final sonuc = await widget.servis.baslat(
        s,
        f,
        onay: true,
        profil: profiliKullan,
      );
      if (mounted) {
        setState(() {
          liste = [sonuc, ...liste];
          foto = null;
          onay = false;
          hata = null;
        });
      }
      await yukle(katalogDa: false);
    } catch (e) {
      if (mounted) {
        setState(() {
          onay = false;
          hata = e is ApiException && e.baglantiHatasiMi
              ? 'İstek sonucu doğrulanamadı. Tekrar göndermeden önce geçmişi yenile.'
              : _hata(e);
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> sil(Deneme d) async {
    final evet = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Denemeyi sil?'),
        content: const Text(
          'Sonuç silinecek. Başlamış dış servis işleminin ücreti geri alınamaz.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (evet != true || !mounted || busy) return;
    setState(() => busy = true);
    try {
      await widget.servis.sil(d);
      if (mounted) setState(() => liste.removeWhere((x) => x.id == d.id));
      await yukle(katalogDa: false);
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void goster(Deneme d) {
    final istek = widget.servis.gorsel(d);
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(d.ad)),
          body: FutureBuilder<Uint8List>(
            future: istek,
            builder: (context, snap) => snap.hasError
                ? Center(child: Text(_hata(snap.error!)))
                : snap.hasData
                ? Center(
                    child: InteractiveViewer(
                      child: Image.memory(
                        snap.data!,
                        errorBuilder: (_, _, _) =>
                            const Text('Görsel açılamadı.'),
                      ),
                    ),
                  )
                : const Center(child: CircularProgressIndicator()),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tumSecenekler = [
      ...katalog?.giysiler ?? <Secim>[],
      ...katalog?.kombinler ?? <Secim>[],
    ];
    final secenekler = tumSecenekler.where((s) => s.uygun).toList();
    final uygunsuzlar = tumSecenekler.where((s) => !s.uygun).toList();
    final secilen = secenekler.where((s) => s.anahtar == secim).firstOrNull;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Sanal deneme'),
        actions: [
          IconButton(
            onPressed: busy || fetching ? null : () => yukle(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text('Bir kıyafet veya 2–10 parçalı bir kombin seç.'),
                if (fetching) const LinearProgressIndicator(),
                if (katalog?.bagli == false)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Görsel servisi kapalı. Önceki sonuçlarını görüntüleyebilirsin.',
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.person_outline),
                    title: const Text('Deneme profilim'),
                    subtitle: Text(
                      katalog?.profilli == true
                          ? 'Ölçüleri ve fotoğrafları yönet'
                          : 'Fotoğraf ve ölçülerle profil oluştur',
                    ),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: busy ? null : profilAc,
                  ),
                ),
                if (katalog?.profilli == true)
                  SwitchListTile(
                    title: const Text('Kayıtlı profilimi kullan'),
                    value: profiliKullan,
                    onChanged: busy
                        ? null
                        : (v) => setState(() {
                            profiliKullan = v;
                            foto = null;
                            onay = false;
                          }),
                  ),
                if (!profiliKullan && foto != null)
                  Image.memory(
                    foto!.baytlar,
                    height: 200,
                    fit: BoxFit.contain,
                    errorBuilder: (_, _, _) => const Text(
                      "Fotoğraf açılamadı. Başka bir fotoğraf seç.",
                    ),
                  ),
                if (!profiliKullan)
                  OutlinedButton.icon(
                    onPressed: busy ? null : fotograf,
                    icon: const Icon(Icons.photo_library_outlined),
                    label: Text(
                      foto == null ? 'Fotoğraf seç' : 'Fotoğrafı değiştir',
                    ),
                  ),
                DropdownButtonFormField<String>(
                  key: ValueKey(secim),
                  initialValue: secilen?.anahtar,
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'Kıyafet veya kombin',
                  ),
                  items: secenekler
                      .map(
                        (s) => DropdownMenuItem(
                          value: s.anahtar,
                          child: Text(
                            '${s.kombin ? "Kombin" : "Kıyafet"} · ${s.ad}',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      )
                      .toList(),
                  onChanged: busy
                      ? null
                      : (v) => setState(() {
                          secim = v;
                          onay = false;
                        }),
                ),
                if (secilen != null)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${secilen.parcalar.length} parça',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          for (final p in secilen.parcalar)
                            Padding(
                              padding: const EdgeInsets.only(top: 6),
                              child: _Parca(p),
                            ),
                        ],
                      ),
                    ),
                  ),
                if (secenekler.isEmpty)
                  const Text(
                    'Gardıroba fotoğraflı kıyafet ekleyerek başlayabilirsin.',
                  ),
                if (uygunsuzlar.isNotEmpty)
                  ExpansionTile(
                    title: Text(
                      'Kullanılamayan seçimler (${uygunsuzlar.length})',
                    ),
                    children: uygunsuzlar
                        .map(
                          (s) => ListTile(
                            title: Text('${s.ad} · ${s.parcalar.length} parça'),
                            subtitle: Text(
                              s.uygunsuzluk ??
                                  'Fotoğraf veya parça sayısı uygun değil.',
                            ),
                          ),
                        )
                        .toList(),
                  ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: onay,
                  onChanged: busy
                      ? null
                      : (v) => setState(() => onay = v ?? false),
                  title: profiliKullan
                      ? const Text(
                          '18 yaşından büyüğüm. Bu deneme için kayıtlı fotoğraflarımın, varsa portremin, ölçülerimin ve kıyafet görsellerimin OpenAI’a gönderilmesini onaylıyorum.',
                        )
                      : const Text(
                          '18 yaşından büyüğüm. Giyinik fotoğrafımın ve kıyafet görsellerinin OpenAI’a gönderilmesini onaylıyorum.',
                        ),
                ),
                const Text(
                  'Ücret doğabilir. Sonuç tahminidir, beden uyumunu garanti etmez.',
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed:
                      busy ||
                          fetching ||
                          !onay ||
                          katalog?.bagli != true ||
                          (!profiliKullan && foto == null) ||
                          secilen == null ||
                          liste.any((d) => d.bekliyor)
                      ? null
                      : () => baslat(secilen),
                  child: Text(busy ? 'Gönderiliyor…' : 'Denemeyi başlat'),
                ),
                if (hata != null)
                  Padding(
                    padding: const EdgeInsets.all(8),
                    child: Text(
                      hata!,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                const Divider(),
                Text(
                  'Denemelerim',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                if (liste.isEmpty && hata == null)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 16),
                    child: Text('Henüz deneme yok.'),
                  ),
                if (hata != null)
                  TextButton(
                    onPressed: busy || fetching ? null : () => yukle(),
                    child: const Text('Yenile'),
                  ),
                for (final d in liste)
                  Card(
                    child: ListTile(
                      title: Text(d.ad),
                      leading: d.bekliyor
                          ? const SizedBox.square(
                              dimension: 24,
                              child: CircularProgressIndicator(),
                            )
                          : Icon(
                              d.durum == 'Succeeded'
                                  ? Icons.image_outlined
                                  : Icons.error_outline,
                            ),
                      subtitle: Text(
                        d.hata ??
                            (d.bekliyor
                                ? 'Görsel hazırlanıyor…'
                                : d.durum == 'Succeeded'
                                ? 'Sonuç hazır'
                                : 'Başarısız'),
                      ),
                      onTap: d.durum == 'Succeeded' ? () => goster(d) : null,
                      trailing: IconButton(
                        onPressed: busy || fetching ? null : () => sil(d),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

class _Sohbet extends StatefulWidget {
  const _Sohbet(this.servis);
  final StudyoServisi servis;
  @override
  State<_Sohbet> createState() => _SohbetState();
}

class _SohbetState extends State<_Sohbet> {
  final input = TextEditingController();
  final akis = ScrollController();
  final kaydedilen = <Oneri, Secim>{};
  void sonaGit() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && akis.hasClients) akis.jumpTo(akis.position.maxScrollExtent);
  });
  Konusma? sohbet;
  bool kalici = false;
  void sifirla() {
    mesajlar.clear();
    input.clear();
    history.clear();
    kaydedilen.clear();
    sohbet = null;
    izin = false;
    hata = null;
    kalici = false;
  }

  Future<void> arsivAc() async {
    if (busy) return;
    setState(() => busy = true);
    try {
      final liste = await widget.servis.arsiv();
      if (!mounted) return;
      setState(() => busy = false);
      final sec = await showModalBottomSheet<Konusma>(
        context: context,
        showDragHandle: true,
        builder: (ctx) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              const ListTile(title: Text('Sohbet arşivi')),
              if (liste.isEmpty)
                const ListTile(title: Text('Henüz kayıtlı sohbet yok.')),
              for (final s in liste)
                ListTile(
                  title: Text(s.ad),
                  subtitle: Text(
                    MaterialLocalizations.of(ctx).formatShortDate(s.tarih),
                  ),
                  onTap: () => Navigator.pop(ctx, s),
                ),
            ],
          ),
        ),
      );
      if (sec == null || !mounted) return;
      setState(() => busy = true);
      final kayitlar = await widget.servis.sohbetAc(sec.id);
      if (mounted) {
        setState(() {
          sifirla();
          kalici = true;
          sohbet = sec;
          mesajlar.addAll(kayitlar);
        });
      }
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    } finally {
      if (mounted) setState(() => busy = false);
      sonaGit();
    }
  }

  Future<void> islem(String istek) async {
    if (busy) return;
    if (istek == 'yeni') {
      setState(sifirla);
      return;
    }
    final s = sohbet;
    if (s == null) return;
    final sil = istek == 'sil';
    String ad = s.ad;
    final kabul = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(sil ? 'Sohbet silinsin mi?' : 'Sohbet adı'),
        content: sil
            ? Text(s.ad)
            : TextFormField(
                initialValue: s.ad,
                maxLength: 80,
                onChanged: (v) => ad = v,
              ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () {
              if (sil || ad.trim().isNotEmpty) Navigator.pop(ctx, true);
            },
            child: Text(sil ? 'Sil' : 'Kaydet'),
          ),
        ],
      ),
    );
    if (kabul != true || !mounted) return;
    setState(() => busy = true);
    try {
      if (sil) {
        await widget.servis.sohbetSil(s.id);
        if (mounted) setState(sifirla);
      } else {
        final yeni = await widget.servis.adlandir(s.id, ad);
        if (mounted) setState(() => sohbet = yeni);
      }
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  final history = <Json>[];
  final mesajlar = <({String soru, Oneri yanit})>[];
  bool izin = false, busy = false;
  String? hata;
  @override
  void dispose() {
    akis.dispose();
    input.dispose();
    super.dispose();
  }

  Future<void> gonder() async {
    final soru = input.text.trim();
    if (soru.isEmpty || busy) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      hata = null;
    });
    sonaGit();
    try {
      final Oneri yanit;
      if (kalici) {
        final sonuc = await widget.servis.mesajYaz(
          sohbet?.id,
          soru,
          izin: izin,
        );
        if (!mounted) return;
        sohbet = sonuc.sohbet;
        yanit = sonuc.yanit;
      } else {
        yanit = await widget.servis.sor(soru, history, izin: izin);
      }
      if (!mounted) return;
      setState(() {
        mesajlar.add((soru: soru, yanit: yanit));
        history.addAll([
          {'role': 'user', 'text': soru},
          {
            'role': 'assistant',
            'text': yanit.metin.length > 1800
                ? yanit.metin.substring(0, 1800)
                : yanit.metin,
            'intent': yanit.niyet,
            'itemIds': yanit.parcalar.take(5).map((p) => p.id).toList(),
          },
        ]);
        while (history.length > 8) {
          history.removeRange(0, 2);
        }
        input.clear();
        hata = null;
      });
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    } finally {
      if (mounted) setState(() => busy = false);
      sonaGit();
    }
  }

  Future<void> kaydet(Oneri o) async {
    if (busy || kaydedilen.containsKey(o)) return;
    final ad = await _adAl(context);
    if (ad == null || !mounted) return;
    try {
      setState(() => busy = true);
      final kayit = await widget.servis.kaydet(
        ad,
        o.parcalar.map((p) => p.id).toList(),
      );
      if (mounted) {
        setState(() {
          kaydedilen[o] = kayit;
          hata = null;
        });
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Kombin kaydedildi.')));
      }
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        sohbet?.ad ?? 'Stil asistanı',
        overflow: TextOverflow.ellipsis,
      ),
      actions: [
        IconButton(
          tooltip: 'Sohbet arşivi',
          onPressed: busy ? null : arsivAc,
          icon: const Icon(Icons.history),
        ),
        PopupMenuButton<String>(
          enabled: !busy,
          onSelected: islem,
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'yeni', child: Text('Yeni sohbet')),
            if (sohbet != null) ...[
              const PopupMenuItem(value: 'ad', child: Text('Yeniden adlandır')),
              const PopupMenuItem(value: 'sil', child: Text('Sohbeti sil')),
            ],
          ],
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              controller: akis,
              padding: const EdgeInsets.all(12),
              children: [
                if (mesajlar.isEmpty)
                  SwitchListTile(
                    value: kalici,
                    title: const Text('Sohbeti arşive kaydet'),
                    subtitle: const Text(
                      'Web ve mobilde aynı hesapla devam et.',
                    ),
                    onChanged: busy ? null : (v) => setState(() => kalici = v),
                  ),
                SwitchListTile(
                  value: izin,
                  onChanged: busy ? null : (v) => setState(() => izin = v),
                  title: const Text('OpenAI kullanımına izin ver'),
                  subtitle: const Text(
                    'Mesajların ve gardırop bilgilerin dış servise iletilebilir. Hava durumu için şehir bilgisi kullanılır.',
                  ),
                ),

                if (mesajlar.isEmpty)
                  Wrap(
                    spacing: 6,
                    children: [
                      for (final soru in [
                        'Ankara’da bugünkü havaya göre ne giyeyim?',
                        'Resmî toplantı için kombin öner.',
                        'Soğuk bir gün için günlük kombin öner.',
                      ])
                        ActionChip(
                          label: Text(soru, maxLines: 2),
                          onPressed: busy
                              ? null
                              : () {
                                  input.text = soru;
                                  input.selection = TextSelection.collapsed(
                                    offset: soru.length,
                                  );
                                },
                        ),
                    ],
                  ),
                const Text('Bugün ne giyeceğini birlikte seçelim.'),
                for (final m in mesajlar) ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: Card(
                      color: Theme.of(context).colorScheme.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: Text(m.soru),
                      ),
                    ),
                  ),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(switch (m.yanit.kaynak) {
                            'ai' => 'Yapay zekâ',
                            'web' => 'Web araştırması',
                            _ => 'Stil önerisi',
                          }, style: Theme.of(context).textTheme.labelMedium),
                          const SizedBox(height: 6),
                          Text(m.yanit.metin),
                          for (final p in m.yanit.parcalar)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: _Parca(p),
                            ),
                          if (m.yanit.bilgi.isNotEmpty)
                            SelectableText(m.yanit.bilgi),
                          if (const [
                                'outfit',
                                'save',
                              ].contains(m.yanit.niyet) &&
                              m.yanit.parcalar.length >= 2)
                            TextButton(
                              onPressed: busy || kaydedilen.containsKey(m.yanit)
                                  ? null
                                  : () => kaydet(m.yanit),
                              child: Text(
                                kaydedilen.containsKey(m.yanit)
                                    ? 'Kaydedildi'
                                    : 'Kombinlerime kaydet',
                              ),
                            ),
                          if (kaydedilen[m.yanit] case final secim?)
                            FilledButton.tonalIcon(
                              icon: const Icon(Icons.checkroom),
                              label: const Text('Sanal denemede aç'),
                              onPressed: busy
                                  ? null
                                  : () => Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => _Denemeler(
                                          widget.servis,
                                          ilkSecim: secim.anahtar,
                                        ),
                                      ),
                                    ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
                if (busy) const LinearProgressIndicator(),
                if (hata != null) Text(hata!),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    enabled: !busy,
                    controller: input,
                    maxLength: 1000,
                    decoration: const InputDecoration(
                      hintText: 'Mesajını yaz…',
                      counterText: '',
                    ),
                    onSubmitted: (_) => gonder(),
                  ),
                ),
                IconButton(
                  onPressed: busy ? null : gonder,
                  icon: const Icon(Icons.send),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
