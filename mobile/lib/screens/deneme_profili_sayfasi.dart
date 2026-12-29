import 'package:flutter/material.dart';

import 'yuz_alani_sayfasi.dart';

import 'package:flutter/services.dart';

import '../services/api_exception.dart';
import '../services/fotograf_secici.dart';
import '../services/studyo_servisi.dart';

class DenemeProfiliSayfasi extends StatefulWidget {
  const DenemeProfiliSayfasi(
    this.servis, {
    super.key,
    this.secici = galeridenFotografSec,
  });
  final StudyoServisi servis;
  final FotografSecici secici;
  @override
  State<DenemeProfiliSayfasi> createState() => _ProfilState();
}

class _ProfilState extends State<DenemeProfiliSayfasi> {
  final form = GlobalKey<FormState>();
  final resimler = <String, SecilenFotograf>{};
  final degerler = <String, int>{};
  late Future<DenemeProfili?> kayit = widget.servis.profilGetir();
  bool onay = false, mesgul = false;
  String? hata;
  String mesaj(Object e) => e is ApiException
      ? (e.durumKodu == 429
            ? 'İstek sınırına ulaştın. Biraz bekle.'
            : e.kullaniciMesaji)
      : 'İşlem tamamlanamadı. Tekrar dene.';

  bool alanDegisti = false;
  YuzAlani? alan;
  Future<void> yuz(DenemeProfili? profil) async {
    if (mesgul) return;
    setState(() => mesgul = true);
    try {
      final foto =
          resimler['front']?.baytlar ?? await widget.servis.onFotograf();
      if (!mounted) return;
      final secilen = await Navigator.push<YuzAlani>(
        context,
        MaterialPageRoute(
          builder: (_) =>
              YuzAlaniSayfasi(foto, alanDegisti ? alan : profil?.alan),
        ),
      );
      if (mounted && secilen != null) {
        setState(() {
          alanDegisti = true;
          alan = secilen;
          onay = false;
          hata = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => hata = mesaj(e));
    } finally {
      if (mounted) setState(() => mesgul = false);
    }
  }

  Future<void> sec(String k) async {
    if (mesgul) return;
    setState(() => mesgul = true);
    try {
      final f = await widget.secici();
      if (f == null || !mounted) return;
      setState(() {
        onay = false;
        if (f.baytlar.isEmpty || f.baytlar.length > 5242880) {
          hata = 'En fazla 5 MB boyutunda bir fotoğraf seç.';
          return;
        }
        if (k == 'front') {
          alan = null;
          alanDegisti = true;
        }
        resimler[k] = f;
        hata = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => hata = 'Galeriye erişilemedi. Fotoğraf iznini kontrol et.',
        );
      }
    } finally {
      if (mounted) setState(() => mesgul = false);
    }
  }

  Future<void> kaydet(bool mevcut) async {
    if (mesgul || !onay || !form.currentState!.validate()) return;
    final sayi = ['front', 'side', 'back'].where(resimler.containsKey).length;
    if (sayi != 3 && (!mevcut || sayi != 0)) {
      setState(() => hata = 'Ön, yan ve arka fotoğrafları birlikte seç.');
      return;
    }
    form.currentState!.save();
    await calistir(
      () => widget.servis.profilKaydet(
        degerler,
        resimler,
        onay: true,
        mevcut: mevcut,
        alanGuncelle: alanDegisti,
        alan: alan,
      ),
      true,
    );
  }

  Future<void> calistir(Future<void> Function() islem, bool varMi) async {
    if (mesgul) return;
    setState(() {
      mesgul = true;
      hata = null;
    });
    try {
      await islem();
      if (mounted) Navigator.pop(context, varMi);
    } catch (e) {
      if (mounted) {
        setState(() {
          mesgul = false;
          onay = false;
          hata = mesaj(e);
        });
      }
    }
  }

  Future<void> sil() async {
    final evet = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Deneme profili silinsin mi?'),
        content: const Text(
          'Kayıtlı fotoğrafların ve ölçülerin silinir. Önceki deneme sonuçlarını ayrıca silebilirsin.',
        ),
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
    if (evet == true && mounted) await calistir(widget.servis.profilSil, false);
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !mesgul,
    child: Scaffold(
      appBar: AppBar(title: const Text('Deneme profilim')),
      body: SafeArea(
        child: FutureBuilder<DenemeProfili?>(
          future: kayit,
          builder: (context, snap) {
            if (snap.connectionState != ConnectionState.done) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snap.hasError) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(mesaj(snap.error!)),
                    TextButton(
                      onPressed: () =>
                          setState(() => kayit = widget.servis.profilGetir()),
                      child: const Text('Tekrar dene'),
                    ),
                  ],
                ),
              );
            }
            final profil = snap.data;
            return Form(
              key: form,
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      profil == null
                          ? 'Üç açıdan tam boy fotoğraf'
                          : 'Kayıtlı profil',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      profil == null
                          ? 'Kendi giyinik fotoğraflarını seç. Her biri en fazla 5 MB olabilir. Portre isteğe bağlıdır.'
                          : 'Ölçüleri tek başına güncelleyebilirsin. Vücut fotoğraflarını değiştirirken üç açıyı birlikte seç. Önceki yüz alanı sıfırlanır.',
                    ),
                    const SizedBox(height: 14),
                    for (final e in StudyoServisi.acilar.entries)
                      Card(
                        child: ListTile(
                          leading: resimler[e.key] == null
                              ? const Icon(Icons.add_photo_alternate_outlined)
                              : Image.memory(
                                  resimler[e.key]!.baytlar,
                                  width: 44,
                                  height: 54,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) =>
                                      const Icon(Icons.broken_image),
                                ),
                          title: Text(e.value),
                          subtitle: Text(
                            resimler.containsKey(e.key)
                                ? 'Seçildi'
                                : profil != null &&
                                      (e.key != 'face' || profil.portre)
                                ? 'Kayıtlı'
                                : e.key == 'face'
                                ? 'İsteğe bağlı'
                                : 'Gerekli',
                          ),
                          trailing: resimler.containsKey(e.key)
                              ? IconButton(
                                  tooltip: 'Seçimi kaldır',
                                  onPressed: mesgul
                                      ? null
                                      : () => setState(() {
                                          if (e.key == 'front') {
                                            alan = null;
                                            alanDegisti = false;
                                          }
                                          resimler.remove(e.key);
                                          onay = false;
                                        }),
                                  icon: const Icon(Icons.close),
                                )
                              : const Icon(Icons.chevron_right),
                          onTap: mesgul ? null : () => sec(e.key),
                        ),
                      ),
                    if (profil != null || resimler.containsKey('front')) ...[
                      OutlinedButton.icon(
                        icon: const Icon(Icons.crop_free),
                        onPressed: mesgul ? null : () => yuz(profil),
                        label: Text(
                          (alanDegisti ? alan : profil?.alan) == null
                              ? 'Yüz alanını seç'
                              : 'Yüz alanını değiştir',
                        ),
                      ),
                      if ((alanDegisti ? alan : profil?.alan) != null)
                        TextButton(
                          onPressed: mesgul
                              ? null
                              : () => setState(() {
                                  alanDegisti = true;
                                  alan = null;
                                  onay = false;
                                }),
                          child: const Text('Yüz alanını kaldır'),
                        ),
                      const Text(
                        'Alan profil kaydedildiğinde uygulanır. Sonuçta yüz benzerliği garanti edilmez.',
                      ),
                    ],
                    const SizedBox(height: 18),
                    Text(
                      'Ölçülerim',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    for (final e in StudyoServisi.olculer.entries)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 7),
                        child: TextFormField(
                          enabled: !mesgul,
                          initialValue: profil?.degerler[e.key]?.toString(),
                          decoration: InputDecoration(
                            labelText: e.value.$1,
                            suffixText: 'cm',
                            hintText: '${e.value.$2}–${e.value.$3}',
                          ),
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(3),
                          ],
                          onChanged: (_) {
                            if (onay) setState(() => onay = false);
                          },
                          validator: (v) =>
                              StudyoServisi.uygunOlcu(
                                e.key,
                                int.tryParse(v ?? ''),
                              )
                              ? null
                              : '${e.value.$2}–${e.value.$3} cm arasında gir.',
                          onSaved: (v) => degerler[e.key] = int.parse(v!),
                        ),
                      ),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: onay,
                      onChanged: mesgul
                          ? null
                          : (v) => setState(() => onay = v ?? false),
                      title: const Text(
                        'Fotoğraflarımın ve ölçülerimin sunucuda şifreli saklanmasını onaylıyorum.',
                      ),
                      subtitle: const Text(
                        'Dış servise gönderim için her denemede ayrıca onay istenir.',
                      ),
                    ),
                    if (hata != null)
                      Text(
                        hata!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    if (mesgul) const LinearProgressIndicator(),
                    FilledButton(
                      onPressed: onay && !mesgul
                          ? () => kaydet(profil != null)
                          : null,
                      child: Text(
                        profil == null ? 'Profili kaydet' : 'Profili güncelle',
                      ),
                    ),
                    if (profil != null)
                      TextButton(
                        onPressed: mesgul ? null : sil,
                        child: const Text('Deneme profilini sil'),
                      ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    ),
  );
}
