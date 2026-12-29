import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';

import '../widgets/ios_gecisi.dart';

import '../logic/form_dogrulama.dart';
import '../models/post.dart';
import '../services/sosyal_repository.dart';
import '../widgets/paylasim_bilesenleri.dart';
import 'paylasim_sayfasi.dart';

/// Normal akış ve yönetim listesi aynı sayfalama ve detay ekranını kullanır.
class SosyalAkisSayfasi extends StatefulWidget {
  const SosyalAkisSayfasi({
    super.key,
    required this.sosyal,
    this.moderasyon = false,
  });
  final SosyalRepository sosyal;
  final bool moderasyon;
  @override
  State<SosyalAkisSayfasi> createState() => _SosyalAkisSayfasiState();
}

class _SosyalAkisSayfasiState extends State<SosyalAkisSayfasi> {
  int _surum = 0;
  Future<void> _ac(Post p) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GonderiDetaySayfasi(sosyal: widget.sosyal, id: p.id),
      ),
    );
    if (mounted) setState(() => _surum++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      actions: [
        if (defaultTargetPlatform == TargetPlatform.iOS && !widget.moderasyon)
          IconButton(
            tooltip: 'Gönderilerim',
            icon: const Icon(Icons.person_outline),
            onPressed: () async {
              await iosGecisi(
                context,
                () => widget.sosyal.servis.api.iosEkrani('/Social/Mine'),
              );
              if (mounted) setState(() => _surum++);
            },
          ),
      ],
      title: Text(widget.moderasyon ? 'Akış moderasyonu' : 'Sosyal akış'),
    ),
    body: SafeArea(
      child: SayfaliListe<Post>(
        key: ValueKey(_surum),
        yukle: (i) => widget.sosyal.akis(i, moderasyon: widget.moderasyon),
        kimlik: (p) => p.id,
        bos: widget.moderasyon ? 'İncelenecek gönderi yok.' : 'Henüz gönderi yok. Kombinlerim ekranından bir kombin paylaşabilirsin.',
        baslik: widget.moderasyon
            ? const ListTile(
                leading: Icon(Icons.shield_outlined),
                title: Text('Gönderi veya yorum kaldırmak için detayı aç.'),
              )
            : null,
        satir: (p) => Card(
          child: InkWell(
            onTap: () => _ac(p),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: _Gonderi(p),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Gonderi extends StatelessWidget {
  const _Gonderi(this.p, [this.sosyal]);
  final SosyalRepository? sosyal;
  final Post p;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          const Icon(Icons.account_circle_outlined),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              p.displayName,
              style: Theme.of(context).textTheme.labelLarge,
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      Text(
        p.outfit?.name ?? p.kombinAdi ?? '',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      if (p.outfit != null)
        KombinOnizleme(p.outfit!.kiyafetler)
      else if (sosyal != null)
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final k in p.parcalar)
              SizedBox(
                width: 90,
                child: Column(
                  children: [
                    if (k.fotograf)
                      _Fotograf(
                        key: ValueKey((p.id, k.id)),
                        sosyal: sosyal!,
                        id: p.id,
                        parca: k.id,
                      )
                    else
                      const Icon(Icons.checkroom),
                    Text(k.ad, textAlign: TextAlign.center),
                  ],
                ),
              ),
          ],
        ),
      if (p.caption.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Text(p.caption),
        ),
      const Divider(height: 24),
      Wrap(
        spacing: 8,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          Icon(
            p.myLike == null ? Icons.favorite_border : Icons.favorite,
            size: 18,
            color: Theme.of(context).colorScheme.primary,
          ),
          Text('${p.likeCount} beğeni'),
          const Icon(Icons.mode_comment_outlined, size: 18),
          Text('${p.commentCount} yorum'),
        ],
      ),
    ],
  );
}

class _Fotograf extends StatefulWidget {
  const _Fotograf({
    super.key,
    required this.sosyal,
    required this.id,
    required this.parca,
  });
  final SosyalRepository sosyal;
  final int id, parca;
  @override
  State<_Fotograf> createState() => _FotografState();
}

class _FotografState extends State<_Fotograf> {
  late final veri = widget.sosyal.servis.api.sosyalResim(
    widget.id,
    widget.parca,
  );
  @override
  Widget build(BuildContext context) => SizedBox(
    height: 94,
    child: FutureBuilder<Uint8List>(
      future: veri,
      builder: (_, s) {
        if (s.hasError) return const Icon(Icons.broken_image_outlined);
        if (!s.hasData) return const Center(child: CircularProgressIndicator());
        return Image.memory(
          s.data!,
          fit: BoxFit.contain,
          errorBuilder: (_, _, _) => const Icon(Icons.broken_image_outlined),
        );
      },
    ),
  );
}

class GonderiDetaySayfasi extends StatefulWidget {
  const GonderiDetaySayfasi({
    super.key,
    required this.sosyal,
    required this.id,
  });
  final SosyalRepository sosyal;
  final int id;
  @override
  State<GonderiDetaySayfasi> createState() => _GonderiDetaySayfasiState();
}

class _GonderiDetaySayfasiState extends State<GonderiDetaySayfasi>
    with KayitIslemi {
  final _yorum = TextEditingController();
  final _form = GlobalKey<FormState>();
  int _surum = 0;
  SosyalRepository get _sosyal => widget.sosyal;
  @override
  void dispose() {
    _yorum.dispose();
    super.dispose();
  }

  void _yenile() => setState(() => _surum++);

  Future<void> _duzenle(Post p) async {
    final sonuc = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            PaylasimSayfasi(sosyal: _sosyal, kombin: p.outfit!, mevcut: p),
      ),
    );
    if (sonuc == true && mounted) _yenile();
  }

  Widget _islemler(Post p) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _Gonderi(p, _sosyal),
      Wrap(
        spacing: 8,
        children: [
          TextButton.icon(
            onPressed: mesgul
                ? null
                : () => uygula(() => _sosyal.begeniyiDegistir(p), _yenile),
            icon: Icon(
              p.myLike == null ? Icons.favorite_border : Icons.favorite,
            ),
            label: Text(p.myLike == null ? 'Beğen' : 'Beğeniyi kaldır'),
          ),
          if (p.outfit != null && _sosyal.sahibiMi(p))
            TextButton.icon(
              icon: const Icon(Icons.edit_outlined),
              onPressed: mesgul ? null : () => _duzenle(p),
              label: const Text('Düzenle'),
            ),
          if (_sosyal.sahibiMi(p) ||
              (p.outfit != null && _sosyal.silebilir(p.userId)))
            TextButton.icon(
              icon: const Icon(Icons.delete_outline),
              onPressed: mesgul
                  ? null
                  : () => silmeOnayi(
                      'Gönderi',
                      () => _sosyal.sil(p),
                      () => Navigator.pop(context),
                    ),
              label: const Text('Gönderiyi sil'),
            ),
        ],
      ),
      const Divider(),
      Text('Yorumlar', style: Theme.of(context).textTheme.titleMedium),
    ],
  );

  Widget _yorumSatiri(Comment y, {required bool eski}) => ListTile(
    title: Text(y.displayName),
    subtitle: Text(y.text),
    trailing:
        (y.userId == _sosyal.hesap.id || eski && _sosyal.silebilir(y.userId))
        ? IconButton(
            icon: const Icon(Icons.delete_outline),
            tooltip: 'Yorumu sil',
            onPressed: mesgul
                ? null
                : () => silmeOnayi('Yorum', () => _sosyal.yorumSil(y), _yenile),
          )
        : null,
  );

  void _gonder() {
    if (!_form.currentState!.validate()) return;
    uygula(() => _sosyal.yorumYaz(widget.id, _yorum.text), () {
      _yorum.clear();
      FocusScope.of(context).unfocus();
      _yenile();
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Gönderi detayı')),
    body: SafeArea(
      child: VeriAlani<Post>(
        key: ValueKey(_surum),
        yukle: () => _sosyal.getir(widget.id),
        icerik: (p) => Column(
          children: [
            if (mesgul) const LinearProgressIndicator(),
            Expanded(
              child: SayfaliListe<Comment>(
                baslik: _islemler(p),
                yukle: (i) => _sosyal.yorumlar(p.id, i, eski: p.outfit != null),
                kimlik: (y) => y.id,
                bos: 'Henüz yorum yok.',
                satir: (y) => _yorumSatiri(y, eski: p.outfit != null),
              ),
            ),
            Form(
              key: _form,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: TextFormField(
                  controller: _yorum,
                  enabled: !mesgul,
                  maxLength: 500,
                  minLines: 1,
                  maxLines: 3,
                  validator: yorumDogrula,
                  decoration: InputDecoration(
                    labelText: 'Yorum yaz',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      onPressed: mesgul ? null : _gonder,
                      tooltip: 'Yorumu gönder',
                      icon: const Icon(Icons.send),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
