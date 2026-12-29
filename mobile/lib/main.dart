import 'package:flutter/material.dart';

import 'screens/gardirobum_sayfasi.dart';
import 'screens/giris_sayfasi.dart';
import 'screens/oturum_kapisi.dart';
import 'services/api_client.dart';
import 'services/kiyafet_repository.dart';
import 'services/oturum_servisi.dart';
import 'services/paylasim_servisi.dart';
import 'services/yonetim_servisi.dart';

void main() {
  runApp(const DigitalGardropApp());
}

class DigitalGardropApp extends StatefulWidget {
  const DigitalGardropApp({
    super.key,
    this.repository,
    this.oturum,
    this.yonetim,
    this.paylasim,
  });

  /// 4. HAFTA: Gardirobum ekraninin veri kaynagi.
  /// Verilmezse Web API kullanilir; testlerde yerel kaynak verilir.
  final KiyafetRepository? repository;

  /// 4. HAFTA: Giris/kayit islemleri. Verilmezse Web API kullanilir.
  final OturumServisi? oturum;

  /// 6. HAFTA: Yonetici islemleri. Verilmezse Web API kullanilir.
  final YonetimServisi? yonetim;
  final PaylasimServisi? paylasim;

  @override
  State<DigitalGardropApp> createState() => _DigitalGardropAppState();
}

class _DigitalGardropAppState extends State<DigitalGardropApp> {
  // Giris ile alinan oturum cerezinin diger isteklerde de kullanilmasi icin
  // tum servisler ayni ApiClient'i paylasir.
  final ApiClient _api = ApiClient();
  late final OturumServisi _oturum = widget.oturum ?? OturumServisi(_api);
  late final KiyafetRepository _repository =
      widget.repository ?? ApiKiyafetRepository(_api);
  late final YonetimServisi _yonetim = widget.yonetim ?? YonetimServisi(_api);

  @override
  void dispose() {
    _api.kapat();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Dijital Gardırop',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF17697C))
            .copyWith(
              primary: const Color(0xFF17697C),
              onPrimary: Colors.white,
              onSurface: const Color(0xFF172B35),
              surface: Colors.white,
              outlineVariant: const Color(0xFFDCE5E9),
            ),
        scaffoldBackgroundColor: const Color(0xFFF4F7F8),
        cardTheme: CardThemeData(
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFDCE5E9)),
          ),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF172B35),
          surfaceTintColor: Colors.transparent,
        ),
        navigationBarTheme: const NavigationBarThemeData(
          backgroundColor: Colors.white,
          indicatorColor: Color(0xFFD9EFF2),
        ),
        useMaterial3: true,
      ),
      // 6. HAFTA: Acilis ekrani oturum durumuna gore secilir
      // (giris ekrani veya alt menulu ana kabuk).
      home: OturumKapisi(
        oturum: _oturum,
        repository: _repository,
        yonetim: _yonetim,
        paylasim: widget.paylasim ?? PaylasimServisi(_api),
      ),
      // 3. HAFTA: Isimli rotalar ile sayfa gecisi
      routes: {
        GardirobumSayfasi.routeName: (context) =>
            GardirobumSayfasi(repository: _repository, oturum: _oturum),
        // 4. HAFTA: Giris ekrani
        GirisSayfasi.routeName: (context) => GirisSayfasi(oturum: _oturum),
      },
    );
  }
}

class AnaSayfa extends StatelessWidget {
  const AnaSayfa({
    super.key,
    this.onGardirobaGit,
    this.islemler,
    this.oturumAcik = false,
    this.hesapAdi,
    this.girisDugmesiniGoster = true,
  });

  /// 6. HAFTA: Alt menülü kabukta "Gardırobumu Aç" sekme değiştirir.
  final VoidCallback? onGardirobaGit;
  final Widget? islemler;
  final bool oturumAcik;
  final String? hesapAdi;

  /// 6. HAFTA: Giriş yapılmışken giriş düğmesi gizlenir.
  final bool girisDugmesiniGoster;

  @override
  Widget build(BuildContext context) {
    // 2. HAFTA: DART VERI TIPLERI

    // String
    String kiyafetAdi = 'Siyah Basic Tişört';
    String kategori = 'Üst Giyim';
    String renk = 'Siyah';

    // int
    int kiyafetSayisi = 3;
    const int maksimumKiyafetSayisi = 100;

    // double
    double fiyat = 249.90;
    double indirimOrani = 0.20;

    // bool: Kiyafetin ozelliginden hesaplanan deger
    bool favoriMi = kiyafetAdi.startsWith('Siyah');

    // Null safety
    String? desen = kiyafetAdi.contains('Desenli') ? 'Desenli' : null;

    String desenBilgisi = desen ?? 'Belirtilmedi';

    // var
    var mevsim = 'Yaz';

    // final
    final String kullaniciAdi = oturumAcik
        ? (hesapAdi ?? '')
        : 'Demo Kullanıcı';

    // Aritmetik operator
    double indirimliFiyat = fiyat * (1 - indirimOrani);

    // Karsilastirma operatoru
    bool kapasiteUygunMu = kiyafetSayisi < maksimumKiyafetSayisi;

    // Liste
    const List<String> kategoriler = [
      'Üst Giyim',
      'Alt Giyim',
      'Ayakkabı',
      'Dış Giyim',
      'Aksesuar',
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('Dijital Gardırop'),
        centerTitle: true,
        backgroundColor: Colors.deepPurple.shade100,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 10),

              const Center(
                child: Icon(
                  Icons.checkroom,
                  size: 75,
                  color: Colors.deepPurple,
                ),
              ),

              const SizedBox(height: 15),

              const Center(
                child: Text(
                  'Gardırobuna Hoş Geldin!',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                ),
              ),

              const SizedBox(height: 10),

              Center(
                child: Text(
                  kullaniciAdi.isEmpty ? 'Merhaba!' : 'Merhaba, $kullaniciAdi!',
                  style: const TextStyle(
                    fontSize: 16,
                    color: Colors.deepPurple,
                  ),
                ),
              ),

              const SizedBox(height: 10),

              const Center(
                child: Text(
                  'Kıyafetlerini yönet, kombinlerini oluştur ve tarzını paylaş.',
                  textAlign: TextAlign.center,
                ),
              ),

              const SizedBox(height: 20),

              // 3. HAFTA: Gardirobum sayfasina gecis
              Center(
                child: FilledButton.icon(
                  key: const Key('gardirobumButonu'),
                  onPressed:
                      onGardirobaGit ??
                      () => Navigator.pushNamed(
                        context,
                        GardirobumSayfasi.routeName,
                      ),
                  icon: const Icon(Icons.checkroom),
                  label: const Text('Gardırobumu Aç'),
                ),
              ),

              // 4. HAFTA: Giris / kayit ekranina gecis
              if (girisDugmesiniGoster)
                Center(
                  child: TextButton.icon(
                    key: const Key('girisSayfasiButonu'),
                    onPressed: () async {
                      final girisYapildi = await Navigator.pushNamed(
                        context,
                        GirisSayfasi.routeName,
                      );
                      if (girisYapildi == true && context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text(
                              'Giriş yapıldı. Gardırobunu açabilirsin.',
                            ),
                          ),
                        );
                      }
                    },
                    icon: const Icon(Icons.login),
                    label: const Text('Giriş yap / Kayıt ol'),
                  ),
                ),

              const SizedBox(height: 25),

              ?islemler,
              if (!oturumAcik) ...[
                const Text(
                  'Örnek veri • Dart alıştırması',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                // GARDIROP OZETI
                SizedBox(
                  width: double.infinity,
                  child: Card(
                    color: Colors.deepPurple.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Gardırop Özeti',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text('Toplam kıyafet: $kiyafetSayisi'),
                          Text(
                            'Kapasite: $kiyafetSayisi / $maksimumKiyafetSayisi',
                          ),
                          Text('Mevsim: $mevsim'),
                          Text(
                            'Kapasite durumu: '
                            '${kapasiteUygunMu ? "Uygun" : "Dolu"}',
                          ),
                        ],
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 25),

                // KATEGORILER
                const Text(
                  'Kıyafet Kategorileri',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: kategoriler.map((kategoriAdi) {
                    return Chip(
                      label: Text(kategoriAdi),
                      backgroundColor: Colors.deepPurple.shade50,
                    );
                  }).toList(),
                ),

                const SizedBox(height: 25),

                // KIYAFETLER
                const Text(
                  'Gardırobum',
                  style: TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 12),

                Card(
                  child: ListTile(
                    leading: Icon(
                      favoriMi ? Icons.favorite : Icons.favorite_border,
                      color: favoriMi ? Colors.red : Colors.grey,
                    ),
                    title: Text(kiyafetAdi),
                    subtitle: Text(
                      '$kategori - $renk\n'
                      'Desen: $desenBilgisi\n'
                      'Fiyat: ${fiyat.toStringAsFixed(2)} TL',
                    ),
                    isThreeLine: true,
                    trailing: Icon(
                      favoriMi ? Icons.star : Icons.star_border,
                      color: Colors.amber,
                    ),
                  ),
                ),

                const Card(
                  child: ListTile(
                    leading: Icon(Icons.checkroom, color: Colors.deepPurple),
                    title: Text('Mavi Kot Pantolon'),
                    subtitle: Text('Alt Giyim - Mavi'),
                  ),
                ),

                const Card(
                  child: ListTile(
                    leading: Icon(Icons.checkroom, color: Colors.deepPurple),
                    title: Text('Beyaz Spor Ayakkabı'),
                    subtitle: Text('Ayakkabı - Beyaz'),
                  ),
                ),

                const SizedBox(height: 20),

                // FIYAT HESAPLAMA
                SizedBox(
                  width: double.infinity,
                  child: Card(
                    color: Colors.green.shade50,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Fiyat Hesaplama',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Normal fiyat: '
                            '${fiyat.toStringAsFixed(2)} TL',
                          ),
                          Text(
                            'İndirim oranı: '
                            '%${(indirimOrani * 100).toStringAsFixed(0)}',
                          ),
                          Text(
                            'İndirimli fiyat: '
                            '${indirimliFiyat.toStringAsFixed(2)} TL',
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
