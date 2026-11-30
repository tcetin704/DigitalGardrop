import 'package:flutter/material.dart';

import '../logic/form_dogrulama.dart';
import '../services/api_exception.dart';
import '../services/oturum_servisi.dart';

/// 4. HAFTA: Kayıt ekranı.
///
/// Başarılı kayıtta ekran, girilen e-posta adresiyle kapanır; giriş ekranı
/// bu adresi otomatik doldurur.
class KayitSayfasi extends StatefulWidget {
  const KayitSayfasi({super.key, required this.oturum});

  final OturumServisi oturum;

  @override
  State<KayitSayfasi> createState() => _KayitSayfasiState();
}

class _KayitSayfasiState extends State<KayitSayfasi> {
  final _formKey = GlobalKey<FormState>();
  final _adController = TextEditingController();
  final _epostaController = TextEditingController();
  final _sifreController = TextEditingController();
  final _sifreTekrarController = TextEditingController();

  bool _gonderiliyor = false;
  String? _hataMesaji;

  @override
  void dispose() {
    _adController.dispose();
    _epostaController.dispose();
    _sifreController.dispose();
    _sifreTekrarController.dispose();
    super.dispose();
  }

  Future<void> _kayitOl() async {
    if (_gonderiliyor || !_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _gonderiliyor = true;
      _hataMesaji = null;
    });

    try {
      await widget.oturum.kayitOl(
        kullaniciAdi: _adController.text,
        eposta: _epostaController.text,
        sifre: _sifreController.text,
        sifreTekrari: _sifreTekrarController.text,
      );
      if (!mounted) return;
      Navigator.pop(context, _epostaController.text.trim());
    } on ApiException catch (hata) {
      if (!mounted) return;
      setState(() => _hataMesaji = hata.kullaniciMesaji);
    } catch (_) {
      if (!mounted) return;
      setState(() => _hataMesaji = 'Beklenmeyen bir hata oluştu.');
    } finally {
      if (mounted) {
        setState(() => _gonderiliyor = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: const Text('Kayıt Ol'), centerTitle: true),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextFormField(
                      key: const Key('kayitAd'),
                      controller: _adController,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Kullanıcı adı',
                        prefixIcon: Icon(Icons.person_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: kullaniciAdiDogrula,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('kayitEposta'),
                      controller: _epostaController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'E-posta',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: epostaDogrula,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('kayitSifre'),
                      controller: _sifreController,
                      obscureText: true,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Şifre (en az 8 karakter)',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: kayitSifresiDogrula,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('kayitSifreTekrar'),
                      controller: _sifreTekrarController,
                      obscureText: true,
                      textInputAction: TextInputAction.done,
                      decoration: const InputDecoration(
                        labelText: 'Şifre tekrarı',
                        prefixIcon: Icon(Icons.lock_outline),
                        border: OutlineInputBorder(),
                      ),
                      validator: (deger) =>
                          sifreTekrariDogrula(deger, _sifreController.text),
                      onFieldSubmitted: (_) => _kayitOl(),
                    ),
                    if (_hataMesaji != null) ...[
                      const SizedBox(height: 16),
                      Container(
                        key: const Key('formHatasi'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: renkler.errorContainer,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          _hataMesaji!,
                          style: TextStyle(color: renkler.onErrorContainer),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const Key('kayitButonu'),
                      onPressed: _gonderiliyor ? null : _kayitOl,
                      child: _gonderiliyor
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Kayıt Ol'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
