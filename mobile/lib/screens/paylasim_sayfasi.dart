import 'package:flutter/material.dart';

import '../logic/form_dogrulama.dart';
import '../models/outfit.dart';
import '../models/post.dart';
import '../services/sosyal_repository.dart';
import '../widgets/paylasim_bilesenleri.dart';

class PaylasimSayfasi extends StatefulWidget {
  const PaylasimSayfasi({
    super.key,
    required this.sosyal,
    required this.kombin,
    this.mevcut,
  });
  final SosyalRepository sosyal;
  final Outfit kombin;
  final Post? mevcut;
  @override
  State<PaylasimSayfasi> createState() => _PaylasimSayfasiState();
}

class _PaylasimSayfasiState extends State<PaylasimSayfasi> with KayitIslemi {
  final _form = GlobalKey<FormState>();
  late final _metin = TextEditingController(
    text: widget.mevcut?.caption ?? widget.kombin.description,
  );
  @override
  void dispose() {
    _metin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.mevcut;
    return Scaffold(
      appBar: AppBar(
        title: Text(p == null ? 'Kombini paylaş' : 'Gönderiyi düzenle'),
      ),
      body: SafeArea(
        child: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              Text(
                widget.kombin.name,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 16),
              KombinOnizleme(widget.kombin.kiyafetler),
              const SizedBox(height: 24),
              TextFormField(
                controller: _metin,
                enabled: !mesgul,
                validator: p == null ? gonderiDogrula : aciklamaDogrula,
                maxLength: p == null ? 1000 : 500,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Gönderi açıklaması',
                  border: OutlineInputBorder(),
                ),
              ),
              const Text(
                'Kombin ve fotoğrafları sosyal akışta diğer kullanıcılara görünür.',
              ),
              const SizedBox(height: 12),
              if (mesgul) const LinearProgressIndicator(),
              FilledButton.icon(
                icon: const Icon(Icons.send_outlined),
                onPressed: mesgul
                    ? null
                    : () {
                        if (!_form.currentState!.validate()) return;
                        uygula(
                          () => p == null
                              ? widget.sosyal.paylas(widget.kombin, _metin.text)
                              : widget.sosyal.duzenle(p, _metin.text),
                          () => Navigator.pop(context, true),
                        );
                      },
                label: Text(p == null ? 'Paylaş' : 'Kaydet'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
