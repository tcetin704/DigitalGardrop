import 'package:flutter/material.dart';

import '../models/clothing_item.dart';
import '../models/post.dart';
import '../services/api_exception.dart';
import 'kiyafet_karti.dart';

String islemMesaji(Object hata) {
  if (hata is! ApiException) return 'Beklenmeyen bir hata oluştu.';
  if (hata.durumKodu == 404 || hata.durumKodu == 405) {
    return 'Kayıt bulunamadı veya sunucu bu API işlemini desteklemiyor.';
  }
  return hata.kullaniciMesaji;
}

class BilgiAlani extends StatelessWidget {
  const BilgiAlani(this.metin, {super.key, this.tekrar});
  final String metin;
  final VoidCallback? tekrar;
  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            tekrar == null ? Icons.info_outline : Icons.error_outline,
            color: Theme.of(context).colorScheme.primary,
            size: 36,
          ),
          const SizedBox(height: 12),
          Text(metin, textAlign: TextAlign.center),
          if (tekrar != null)
            TextButton.icon(
              onPressed: tekrar,
              icon: const Icon(Icons.refresh),
              label: const Text('Tekrar dene'),
            ),
        ],
      ),
    ),
  );
}

class KombinOnizleme extends StatelessWidget {
  const KombinOnizleme(this.liste, {super.key});
  final List<ClothingItem> liste;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final k in liste)
        Tooltip(
          message: k.name,
          child: SizedBox(
            width: 88,
            child: Column(
              children: [
                KiyafetGorseli(kiyafet: k),
                const SizedBox(height: 4),
                Text(
                  k.name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ),
    ],
  );
}

/// Aynı ekranda bir yazma bitmeden ikincisi başlamaz.
mixin KayitIslemi<T extends StatefulWidget> on State<T> {
  bool mesgul = false;
  Future<void> uygula(
    Future<void> Function() kaydet,
    VoidCallback basarili,
  ) async {
    if (mesgul) return;
    setState(() => mesgul = true);
    try {
      await kaydet();
      if (mounted && ModalRoute.of(context)?.isCurrent == true) basarili();
    } on ApiException catch (hata) {
      if (mounted && hata.tur != ApiHataTuru.oturumSuresiDoldu) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(islemMesaji(hata))));
      }
    } finally {
      if (mounted) setState(() => mesgul = false);
    }
  }

  Future<void> silmeOnayi(
    String ad,
    Future<void> Function() sil,
    VoidCallback basarili,
  ) async {
    if (mesgul) return;
    final onay = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$ad silinsin mi?'),
        content: const Text('Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (mounted && onay == true) await uygula(sil, basarili);
  }
}

class VeriAlani<T> extends StatefulWidget {
  const VeriAlani({super.key, required this.yukle, required this.icerik});
  final Future<T> Function() yukle;
  final Widget Function(T) icerik;
  @override
  State<VeriAlani<T>> createState() => _VeriAlaniState<T>();
}

class _VeriAlaniState<T> extends State<VeriAlani<T>> {
  late Future<T> _veri = widget.yukle();
  @override
  Widget build(BuildContext context) => FutureBuilder<T>(
    future: _veri,
    builder: (context, sonuc) {
      if (sonuc.connectionState != ConnectionState.done) {
        return const Center(child: CircularProgressIndicator());
      }
      if (sonuc.hasError) {
        return BilgiAlani(
          islemMesaji(sonuc.error!),
          tekrar: () => setState(() => _veri = widget.yukle()),
        );
      }
      return widget.icerik(sonuc.requireData);
    },
  );
}

/// Sonraki sayfa hata verirse mevcut liste ve sayfa numarası korunur.
class SayfaliListe<T> extends StatefulWidget {
  const SayfaliListe({
    super.key,
    required this.yukle,
    required this.satir,
    required this.kimlik,
    required this.bos,
    this.baslik,
  });
  final Future<Sayfa<T>> Function(int) yukle;
  final Widget Function(T) satir;
  final int Function(T) kimlik;
  final String bos;
  final Widget? baslik;
  @override
  State<SayfaliListe<T>> createState() => _SayfaliListeState<T>();
}

class _SayfaliListeState<T> extends State<SayfaliListe<T>> {
  final _kayitlar = <int, T>{};
  int _siradaki = 1;
  bool _bekle = false, _devam = true;
  ApiException? _hata;
  @override
  void initState() {
    super.initState();
    _yukle();
  }

  Future<void> _yukle({bool yenile = false}) async {
    if (_bekle) return;
    final sayfa = yenile ? 1 : _siradaki;
    setState(() {
      _bekle = true;
      _hata = null;
    });
    try {
      final sonuc = await widget.yukle(sayfa);
      if (!mounted) return;
      if (yenile) _kayitlar.clear();
      for (final e in sonuc.kayitlar) {
        _kayitlar[widget.kimlik(e)] = e;
      }
      _siradaki = sayfa + 1;
      _devam = sonuc.devamiVar;
    } on ApiException catch (hata) {
      if (yenile) {
        _kayitlar.clear();
        _siradaki = 1;
      }
      _hata = hata;
    } finally {
      if (mounted) setState(() => _bekle = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final liste = _kayitlar.values.toList();
    return RefreshIndicator(
      onRefresh: () => _yukle(yenile: true),
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: liste.length + 2,
        itemBuilder: (context, i) {
          if (i == 0) return widget.baslik ?? const SizedBox.shrink();
          if (i <= liste.length) return widget.satir(liste[i - 1]);
          if (_bekle) {
            return const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (_hata != null) {
            return BilgiAlani(islemMesaji(_hata!), tekrar: _yukle);
          }
          if (liste.isEmpty) return BilgiAlani(widget.bos);
          if (_devam) {
            return TextButton(
              onPressed: _yukle,
              child: const Text('Daha fazla göster'),
            );
          }
          return const SizedBox(height: 24);
        },
      ),
    );
  }
}
