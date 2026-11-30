import 'package:flutter/material.dart';

import '../logic/form_dogrulama.dart';
import '../services/api_exception.dart';
import '../services/oturum_servisi.dart';
import 'kayit_sayfasi.dart';

/// 4. HAFTA: Giriş ekranı.
///
/// Web sitesindeki hesapla giriş yapılır. Başarılı girişte ekran `true`
/// sonucuyla kapanır; çağıran ekran veriyi yeniden yükleyebilir.
class GirisSayfasi extends StatefulWidget {
  const GirisSayfasi({super.key, required this.oturum});

  static const String routeName = '/giris';

  final OturumServisi oturum;

  @override
  State<GirisSayfasi> createState() => _GirisSayfasiState();
}

class _GirisSayfasiState extends State<GirisSayfasi> {
  final _formKey = GlobalKey<FormState>();
  final _epostaController = TextEditingController();
  final _sifreController = TextEditingController();

  bool _gonderiliyor = false;
  bool _sifreGizli = true;
  String? _hataMesaji;

  @override
  void dispose() {
    _epostaController.dispose();
    _sifreController.dispose();
    super.dispose();
  }

  Future<void> _girisYap() async {
    if (_gonderiliyor || !_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _gonderiliyor = true;
      _hataMesaji = null;
    });

    try {
      await widget.oturum.girisYap(
        eposta: _epostaController.text,
        sifre: _sifreController.text,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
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

  Future<void> _kayitSayfasinaGit() async {
    final kayitliEposta = await Navigator.push<String>(
      context,
      MaterialPageRoute(builder: (_) => KayitSayfasi(oturum: widget.oturum)),
    );
    if (kayitliEposta == null || !mounted) {
      return;
    }
    _epostaController.text = kayitliEposta;
    _sifreController.clear();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Kayıt başarılı. Şimdi giriş yapabilirsin.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Giriş Yap'), centerTitle: true),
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
                    Icon(
                      Icons.checkroom,
                      size: 64,
                      color: tema.colorScheme.primary,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Dijital Gardırop hesabına giriş yap',
                      textAlign: TextAlign.center,
                      style: tema.textTheme.titleLarge,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Web sitesindeki hesabınla giriş yapabilirsin.',
                      textAlign: TextAlign.center,
                      style: tema.textTheme.bodySmall,
                    ),
                    const SizedBox(height: 24),
                    TextFormField(
                      key: const Key('girisEposta'),
                      controller: _epostaController,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      decoration: const InputDecoration(
                        labelText: 'E-posta',
                        prefixIcon: Icon(Icons.email_outlined),
                        border: OutlineInputBorder(),
                      ),
                      validator: epostaDogrula,
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      key: const Key('girisSifre'),
                      controller: _sifreController,
                      obscureText: _sifreGizli,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      decoration: InputDecoration(
                        labelText: 'Şifre',
                        prefixIcon: const Icon(Icons.lock_outline),
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          tooltip: _sifreGizli ? 'Şifreyi göster' : 'Şifreyi gizle',
                          icon: Icon(
                            _sifreGizli
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                          ),
                          onPressed: () =>
                              setState(() => _sifreGizli = !_sifreGizli),
                        ),
                      ),
                      validator: girisSifresiDogrula,
                      onFieldSubmitted: (_) => _girisYap(),
                    ),
                    if (_hataMesaji != null) ...[
                      const SizedBox(height: 16),
                      _HataKutusu(mesaj: _hataMesaji!),
                    ],
                    const SizedBox(height: 24),
                    FilledButton(
                      key: const Key('girisButonu'),
                      onPressed: _gonderiliyor ? null : _girisYap,
                      child: _gonderiliyor
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Giriş Yap'),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      key: const Key('kayitOlBaglantisi'),
                      onPressed: _gonderiliyor ? null : _kayitSayfasinaGit,
                      child: const Text('Hesabın yok mu? Kayıt ol'),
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

/// Giriş/kayıt ekranlarında sunucu hatasını gösteren kutu.
class _HataKutusu extends StatelessWidget {
  const _HataKutusu({required this.mesaj});

  final String mesaj;

  @override
  Widget build(BuildContext context) {
    final renkler = Theme.of(context).colorScheme;
    return Container(
      key: const Key('formHatasi'),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: renkler.errorContainer,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Icon(Icons.error_outline, color: renkler.onErrorContainer),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              mesaj,
              style: TextStyle(color: renkler.onErrorContainer),
            ),
          ),
        ],
      ),
    );
  }
}
