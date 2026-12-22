import 'package:flutter/material.dart';

import '../logic/form_dogrulama.dart';
import '../logic/gardirop_islemleri.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';
import '../services/kombin_repository.dart';
import '../services/sosyal_repository.dart';
import '../widgets/kiyafet_karti.dart';
import '../widgets/paylasim_bilesenleri.dart';
import 'paylasim_sayfasi.dart';

class KombinSayfasi extends StatefulWidget {
  const KombinSayfasi({super.key, required this.repository, this.sosyal});
  final KombinRepository repository;
  final SosyalRepository? sosyal;
  @override
  State<KombinSayfasi> createState() => _KombinSayfasiState();
}

class _KombinSayfasiState extends State<KombinSayfasi> {
  int _surum = 0;
  void _yenile() => setState(() => _surum++);
  Future<void> _ac(Outfit? k) async {
    final sonuc = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => k == null
            ? KombinFormSayfasi(repository: widget.repository)
            : KombinDetaySayfasi(
                repository: widget.repository,
                id: k.id,
                sosyal: widget.sosyal,
              ),
      ),
    );
    if (mounted && (sonuc == true || k != null)) _yenile();
  }

  @override
  Widget build(BuildContext context) {
    final repo = widget.repository;
    return Scaffold(
      appBar: AppBar(
        title: Text(repo.yerel ? 'Taslaklarım' : 'Kombinlerim'),
        actions: [
          IconButton(
            onPressed: _yenile,
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            if (repo.yerel)
              const ListTile(
                leading: Icon(Icons.phone_android),
                title: Text('Yalnızca bu oturumda'),
                subtitle: Text(
                  'Taslaklar paylaşılmaz. Çıkışta veya uygulama kapanınca silinir.',
                ),
              ),
            Expanded(
              child: VeriAlani<List<Outfit>>(
                key: ValueKey(_surum),
                yukle: repo.listele,
                icerik: (liste) {
                  if (liste.isEmpty) {
                    return const BilgiAlani(
                      'Henüz kombin yok. Gardırobundan parçalar seçerek başla.',
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.fromLTRB(12, 8, 12, 88),
                    itemCount: liste.length,
                    itemBuilder: (context, i) {
                      final k = liste[i];
                      return Card(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => _ac(k),
                          child: Padding(
                            padding: const EdgeInsets.all(16),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        k.name,
                                        style: Theme.of(context)
                                            .textTheme
                                            .titleLarge,
                                      ),
                                    ),
                                    Text('${k.items.length} parça'),
                                    const Icon(Icons.chevron_right),
                                  ],
                                ),
                                if (k.description.isNotEmpty)
                                  Text(
                                    k.description,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                const SizedBox(height: 12),
                                KombinOnizleme(k.kiyafetler.take(3).toList()),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _ac(null),
        icon: const Icon(Icons.add),
        label: Text(repo.yerel ? 'Taslak oluştur' : 'Kombin oluştur'),
      ),
    );
  }
}

class KombinDetaySayfasi extends StatefulWidget {
  const KombinDetaySayfasi({
    super.key,
    required this.repository,
    required this.id,
    this.sosyal,
  });
  final KombinRepository repository;
  final int id;
  final SosyalRepository? sosyal;
  @override
  State<KombinDetaySayfasi> createState() => _KombinDetaySayfasiState();
}

class _KombinDetaySayfasiState extends State<KombinDetaySayfasi>
    with KayitIslemi {
  int _surum = 0;
  Future<void> _duzenle(Outfit k) async {
    final kayit = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) =>
            KombinFormSayfasi(repository: widget.repository, mevcut: k),
      ),
    );
    if (mounted && kayit == true) setState(() => _surum++);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.repository.yerel ? 'Taslak detayı' : 'Kombin detayı'),
    ),
    body: VeriAlani<Outfit>(
      key: ValueKey(_surum),
      yukle: () => widget.repository.getir(widget.id),
      icerik: (k) => ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Text(k.name, style: Theme.of(context).textTheme.headlineSmall),
          if (k.description.isNotEmpty) Text(k.description),
          const SizedBox(height: 16),
          KombinOnizleme(k.kiyafetler),
          const Divider(height: 32),
          for (final parca in k.kiyafetler)
            ListTile(
              leading: Icon(kategoriIkonu(parca.category)),
              title: Text(parca.name),
              subtitle: Text('${parca.category} • ${parca.color}'),
            ),
          if (mesgul) const LinearProgressIndicator(),
          if (!widget.repository.yerel && widget.sosyal != null)
            FilledButton.icon(
              onPressed: mesgul
                  ? null
                  : () async {
                      final paylasildi = await Navigator.push<bool>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PaylasimSayfasi(
                            sosyal: widget.sosyal!,
                            kombin: k,
                          ),
                        ),
                      );
                      if (context.mounted && paylasildi == true) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Kombin paylaşıldı.')),
                        );
                      }
                    },
              icon: const Icon(Icons.share_outlined),
              label: const Text('Kombini paylaş'),
            ),
          OutlinedButton.icon(
            onPressed: mesgul ? null : () => _duzenle(k),
            icon: const Icon(Icons.edit_outlined),
            label: const Text('Düzenle'),
          ),
          TextButton.icon(
            onPressed: mesgul
                ? null
                : () => silmeOnayi(
                    'Kombin',
                    () => widget.repository.sil(k),
                    () => Navigator.pop(context, true),
                  ),
            icon: const Icon(Icons.delete_outline),
            label: const Text('Sil'),
          ),
        ],
      ),
    ),
  );
}

class KombinFormSayfasi extends StatefulWidget {
  const KombinFormSayfasi({super.key, required this.repository, this.mevcut});
  final KombinRepository repository;
  final Outfit? mevcut;
  @override
  State<KombinFormSayfasi> createState() => _KombinFormSayfasiState();
}

class _KombinFormSayfasiState extends State<KombinFormSayfasi>
    with KayitIslemi {
  final _form = GlobalKey<FormState>();
  late final _ad = TextEditingController(text: widget.mevcut?.name);
  late final _aciklama = TextEditingController(
    text: widget.mevcut?.description,
  );
  late final _secim =
      widget.mevcut?.items.map((e) => e.clothingItemId).toSet() ?? <int>{};
  String _kategori = tumKategoriler;
  String? _hata;
  @override
  void dispose() {
    _ad.dispose();
    _aciklama.dispose();
    super.dispose();
  }

  void _kaydet(List<ClothingItem> secilen) {
    setState(() => _hata = parcalariDogrula(secilen.map((k) => k.id)));
    if (!_form.currentState!.validate() || _hata != null) return;
    uygula(
      () => widget.repository.kaydet(
        mevcut: widget.mevcut,
        ad: _ad.text,
        aciklama: _aciklama.text,
        parcalar: secilen,
      ),
      () => Navigator.pop(context, true),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.mevcut == null ? 'Yeni kombin' : 'Kombini düzenle'),
    ),
    body: SafeArea(
      child: VeriAlani<List<ClothingItem>>(
        yukle: widget.repository.secenekler,
        icerik: (liste) {
          if (liste.length < 2) {
            return const BilgiAlani(
              'Kombin için önce gardırobuna en az iki kıyafet ekle.',
            );
          }
          final secilen = liste.where((k) => _secim.contains(k.id)).toList();
          final gorunen = kiyafetleriFiltrele(liste, kategori: _kategori);
          return Form(
            key: _form,
            child: Column(
              children: [
                Expanded(
                  child: CustomScrollView(
                    slivers: [
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TextFormField(
                                controller: _ad,
                                enabled: !mesgul,
                                validator: kombinAdiDogrula,
                                maxLength: 80,
                                decoration: const InputDecoration(
                                  labelText: 'Kombin adı',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              TextFormField(
                                controller: _aciklama,
                                enabled: !mesgul,
                                maxLines: 2,
                                maxLength: 500,
                                validator: aciklamaDogrula,
                                decoration: const InputDecoration(
                                  labelText: 'Açıklama',
                                  border: OutlineInputBorder(),
                                ),
                              ),
                              Text(
                                'Ön izleme • ${secilen.length} parça',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              if (secilen.length < _secim.length)
                                const Text(
                                  'Artık gardırobunda olmayan parçalar kaydedilmeyecek.',
                                ),
                              if (secilen.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 12,
                                  ),
                                  child: KombinOnizleme(secilen),
                                ),
                              Wrap(
                                spacing: 8,
                                children: [
                                  for (final ad in [
                                    tumKategoriler,
                                    ...filtreKategorileri(liste, []),
                                  ])
                                    ChoiceChip(
                                      label: Text(ad),
                                      selected: _kategori == ad,
                                      onSelected: mesgul
                                          ? null
                                          : (_) =>
                                                setState(() => _kategori = ad),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      SliverList.builder(
                        itemCount: gorunen.length,
                        itemBuilder: (context, i) {
                          final k = gorunen[i];
                          return CheckboxListTile(
                            key: ValueKey('parca-${k.id}'),
                            value: _secim.contains(k.id),
                            secondary: KiyafetGorseli(kiyafet: k),
                            title: Text(k.name),
                            subtitle: Text(k.category),
                            onChanged: mesgul
                                ? null
                                : (sec) => setState(() {
                                    if (sec == true) {
                                      _secim.add(k.id);
                                    } else {
                                      _secim.remove(k.id);
                                    }
                                    _hata = null;
                                  }),
                          );
                        },
                      ),
                    ],
                  ),
                ),
                if (_hata != null)
                  Text(
                    _hata!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (mesgul) const LinearProgressIndicator(),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: FilledButton.icon(
                    onPressed: mesgul ? null : () => _kaydet(secilen),
                    icon: const Icon(Icons.check),
                    label: Text(
                      widget.repository.yerel ? 'Taslağı kaydet' : 'Kaydet',
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  );
}
