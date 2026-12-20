import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../models/clothing_item.dart';
import '../services/api_exception.dart';
import '../services/fotograf_secici.dart';
import '../services/studyo_servisi.dart';

String _hata(Object e) => e is ApiException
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
    appBar: AppBar(title: const Text('Dijital Gardırop')),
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
  return showDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Kombin adı'),
      content: TextField(
        autofocus: true,
        maxLength: 80,
        onChanged: (s) => ad = s,
        decoration: const InputDecoration(hintText: 'Örneğin hafta sonu'),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Vazgeç'),
        ),
        FilledButton(
          onPressed: () {
            if (ad.trim().length >= 3) Navigator.pop(context, ad.trim());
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
  const _Denemeler(this.servis);
  final StudyoServisi servis;
  @override
  State<_Denemeler> createState() => _DenemelerState();
}

class _DenemelerState extends State<_Denemeler> {
  Katalog? katalog;
  List<Deneme> liste = [];
  String? secim, hata;
  SecilenFotograf? foto;
  bool onay = false, busy = false, loading = true, fetching = false;
  Timer? timer;
  @override
  void initState() {
    super.initState();
    yukle();
    timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (liste.any((e) => e.bekliyor)) yukle(katalogDa: false);
    });
  }

  @override
  void dispose() {
    timer?.cancel();
    super.dispose();
  }

  Future<void> yukle({bool katalogDa = true}) async {
    if (fetching) return;
    fetching = true;
    try {
      final k = katalogDa ? await widget.servis.katalog() : katalog;
      final d = await widget.servis.denemeler();
      if (mounted) {
        setState(() {
          katalog = k;
          liste = d;
          hata = null;
          loading = false;
          if (![
            ...k?.giysiler ?? <Secim>[],
            ...k?.kombinler ?? <Secim>[],
          ].any((s) => s.anahtar == secim && s.uygun)) {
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
      fetching = false;
    }
  }

  Future<void> fotograf() async {
    try {
      final f = await galeridenFotografSec();
      if (!mounted || f == null) return;
      setState(() {
        foto = f.baytlar.length <= 5242880 ? f : null;
        onay = false;
        hata = foto == null ? 'Fotoğraf 5 MB sınırını aşıyor.' : null;
      });
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    }
  }

  Future<void> baslat(Secim s) async {
    final f = foto;
    if (f == null || !onay || busy) return;
    setState(() => busy = true);
    try {
      final sonuc = await widget.servis.baslat(s, f, onay: true);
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
      if (mounted) setState(() => hata = _hata(e));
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
    if (evet != true || !mounted) return;
    try {
      await widget.servis.sil(d);
      if (mounted) setState(() => liste.removeWhere((x) => x.id == d.id));
      await yukle(katalogDa: false);
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    }
  }

  void goster(Deneme d) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          appBar: AppBar(title: Text(d.ad)),
          body: FutureBuilder<Uint8List>(
            future: widget.servis.gorsel(d),
            builder: (context, snap) => snap.hasError
                ? Center(child: Text(_hata(snap.error!)))
                : snap.hasData
                ? Center(
                    child: InteractiveViewer(child: Image.memory(snap.data!)),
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
          IconButton(onPressed: () => yukle(), icon: const Icon(Icons.refresh)),
        ],
      ),
      body: loading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Kendi giyinik fotoğrafını ve gardırobundaki parçayı seç.',
                ),
                if (katalog?.bagli != true)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(12),
                      child: Text(
                        'Görsel servisi hazır değil. Kontrollü hata gösterilecek.',
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                if (foto != null)
                  Image.memory(foto!.baytlar, height: 200, fit: BoxFit.contain),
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
                  onChanged: busy ? null : (v) => setState(() => secim = v),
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
                            title: Text(s.ad),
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
                  title: const Text(
                    '18 yaşından büyüğüm. Giyinik fotoğrafımın ve kıyafet görsellerinin OpenAI’a gönderilmesini onaylıyorum.',
                  ),
                ),
                const Text(
                  'Ücretli API kullanabilir. Görsel tahmindir. Kaynak fotoğraf uygulama veritabanında saklanmaz.',
                ),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed:
                      busy ||
                          !onay ||
                          foto == null ||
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
                for (final d in liste)
                  Card(
                    child: ListTile(
                      title: Text(d.ad),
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
                        onPressed: () => sil(d),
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
  final history = <Json>[];
  final mesajlar = <({String soru, Oneri yanit})>[];
  bool izin = false, busy = false;
  String? hata;
  @override
  void dispose() {
    input.dispose();
    super.dispose();
  }

  Future<void> gonder() async {
    final soru = input.text.trim();
    if (soru.isEmpty || busy) return;
    setState(() => busy = true);
    try {
      final yanit = await widget.servis.sor(soru, history, izin: izin);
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
    }
  }

  Future<void> kaydet(Oneri o) async {
    final ad = await _adAl(context);
    if (ad == null || !mounted) return;
    try {
      await widget.servis.kaydet(ad, o.parcalar.map((p) => p.id).toList());
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(const SnackBar(content: Text('Kombin kaydedildi.')));
      }
    } catch (e) {
      if (mounted) setState(() => hata = _hata(e));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Stil asistanı')),
    body: SafeArea(
      child: Column(
        children: [
          SwitchListTile(
            value: izin,
            onChanged: busy ? null : (v) => setState(() => izin = v),
            title: const Text('OpenAI kullanımına izin ver'),
            subtitle: const Text(
              'Mesajların ve gardırop bilgilerin dış servise iletilebilir. Hava durumu için şehir bilgisi kullanılır.',
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(12),
              children: [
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
                          Text(m.yanit.metin),
                          for (final p in m.yanit.parcalar)
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: _Parca(p),
                            ),
                          if (m.yanit.bilgi.isNotEmpty) Text(m.yanit.bilgi),
                          if (m.yanit.niyet == 'outfit' &&
                              m.yanit.parcalar.length >= 2)
                            TextButton(
                              onPressed: () => kaydet(m.yanit),
                              child: const Text('Kombinlerime kaydet'),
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
