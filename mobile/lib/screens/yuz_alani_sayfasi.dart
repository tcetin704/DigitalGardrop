import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../services/studyo_servisi.dart';

class YuzAlaniSayfasi extends StatefulWidget {
  const YuzAlaniSayfasi(this.veri, this.onceki, {super.key});
  final Uint8List veri;
  final YuzAlani? onceki;
  @override
  State<YuzAlaniSayfasi> createState() => _AlanState();
}

class _AlanState extends State<YuzAlaniSayfasi> {
  late final Future<ui.Image> resim = _ac();
  ui.Image? kaynak;
  Offset? bas;
  late YuzAlani? alan = widget.onceki;
  Future<ui.Image> _ac() async {
    final codec = await ui.instantiateImageCodec(
      widget.veri,
      targetWidth: 900,
      allowUpscaling: false,
    );
    try {
      final f = await codec.getNextFrame();
      if (!mounted) {
        f.image.dispose();
        throw const FormatException();
      }
      return kaynak = f.image;
    } finally {
      codec.dispose();
    }
  }

  @override
  void dispose() {
    kaynak?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final a = alan;
    return Scaffold(
      appBar: AppBar(title: const Text('Yüz koruma alanı')),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            children: [
              const Text(
                'Yüzünü çevreleyen bir dikdörtgen çiz. Yeni bir seçim çizerek alanı değiştirebilirsin.',
              ),
              const SizedBox(height: 12),
              Expanded(
                child: FutureBuilder<ui.Image>(
                  future: resim,
                  builder: (context, snap) {
                    if (snap.hasError) {
                      return const Center(child: Text('Fotoğraf açılamadı.'));
                    }
                    final img = snap.data;
                    if (img == null) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    return Center(
                      child: AspectRatio(
                        aspectRatio: img.width / img.height,
                        child: LayoutBuilder(
                          builder: (context, c) {
                            final w = c.maxWidth, h = c.maxHeight;
                            Offset nokta(Offset p) => Offset(
                              (p.dx / w).clamp(0, 1) * 10000,
                              (p.dy / h).clamp(0, 1) * 10000,
                            );
                            return GestureDetector(
                              key: const Key('yuzSecimi'),
                              onPanDown: (d) => bas = nokta(d.localPosition),
                              onPanUpdate: (d) {
                                if (bas == null) return;
                                final r = Rect.fromPoints(
                                  bas!,
                                  nokta(d.localPosition),
                                );
                                setState(
                                  () => alan = YuzAlani(
                                    r.left.round(),
                                    r.top.round(),
                                    r.right.round() - r.left.round(),
                                    r.bottom.round() - r.top.round(),
                                  ),
                                );
                              },
                              child: Stack(
                                fit: StackFit.expand,
                                children: [
                                  RawImage(image: img, fit: BoxFit.fill),
                                  if (a != null)
                                    Positioned(
                                      left: w * a.x / 10000,
                                      top: h * a.y / 10000,
                                      width: w * a.en / 10000,
                                      height: h * a.boy / 10000,
                                      child: DecoratedBox(
                                        decoration: BoxDecoration(
                                          color: Colors.white24,
                                          border: Border.all(
                                            color: a.gecerli
                                                ? Colors.cyanAccent
                                                : Colors.red,
                                            width: 3,
                                          ),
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
                  },
                ),
              ),
              if (a != null && !a.gecerli)
                const Text(
                  'Alan çok küçük veya büyük. Yüz çevresini tekrar seç.',
                ),
              FilledButton(
                onPressed: a?.gecerli == true
                    ? () => Navigator.pop(context, a)
                    : null,
                child: const Text('Alanı kullan'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
