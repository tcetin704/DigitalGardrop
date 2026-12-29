import 'dart:io';

import 'package:digital_gardrop_mobile/models/kiyafet_form_verisi.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';

import 'package:flutter/foundation.dart';

import 'package:http/http.dart' as http;
import 'package:digital_gardrop_mobile/services/sosyal_repository.dart';

import 'package:flutter_test/flutter_test.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/oturum_servisi.dart';
import 'package:digital_gardrop_mobile/services/studyo_servisi.dart';
import 'package:digital_gardrop_mobile/services/fotograf_secici.dart';
import 'package:digital_gardrop_mobile/services/paylasim_servisi.dart';
import 'package:digital_gardrop_mobile/services/kombin_repository.dart';
import 'package:digital_gardrop_mobile/services/kiyafet_repository.dart';

void main() {
  test(
    'İzole API sunucusunda mobil oturum, kombin, sohbet ve profil',
    () async {
      final denetim = _Web();
      final api = ApiClient(
        client: denetim,
        tabanAdres: 'http://127.0.0.1:51987',
      );
      addTearDown(api.kapat);
      final oturum = OturumServisi(api);
      final n = DateTime.now().microsecondsSinceEpoch;
      final mail = 'test$n@example.invalid';
      final sifre = 'Test!Aa$n';
      await oturum.kayitOl(
        kullaniciAdi: 'Mobil Test',
        eposta: mail,
        sifre: sifre,
        sifreTekrari: sifre,
      );
      await oturum.girisYap(eposta: mail, sifre: sifre);
      final hesap = await oturum.hesapBilgisiniGetir();
      final dolap = ApiKiyafetRepository(api);
      final kategoriler = await dolap.kategorileriGetir();
      expect(kategoriler, isNotEmpty);
      KiyafetFormVerisi form(String ad) => KiyafetFormVerisi(
        name: ad,
        categoryId: kategoriler.first.id,
        color: 'Mavi',
        season: 'Kış',
        style: 'Günlük',
      );
      final yeni = await dolap.kiyafetEkle(form('Deneme'));
      expect((await dolap.kiyafetGetir(yeni.id)).name, 'Deneme');
      await dolap.kiyafetGuncelle(yeni.id, form('Lacivert'));
      expect((await dolap.kiyafetGetir(yeni.id)).name, 'Lacivert');
      await dolap.kiyafetSil(yeni.id);
      await expectLater(
        dolap.kiyafetGetir(yeni.id),
        throwsA(isA<ApiException>().having((e) => e.durumKodu, 'HTTP', 404)),
      );
      debugPrint('Kategori ve tam kıyafet CRUD doğrulandı');
      final servis = StudyoServisi(api);
      for (final sayfa in [
        '/ClothingItems/Create',
        '/ClothingItems/CreateBatch',
        '/TryOn/Podium',
        '/Social/Mine',
        '/StyleAssistant',
      ]) {
        expect((await denetim.ac(sayfa)).statusCode, 200, reason: sayfa);
      }
      expect((await denetim.ac('/SocialModeration')).statusCode, isNot(200));
      debugPrint('MVC ekranları ve moderasyon yetkisi doğrulandı');

      expect((await servis.katalog()).bagli, isFalse);
      for (final k in [1, 2]) {
        await api.postJson('/api/clothingitems', {
          'name': k == 1 ? 'Gömlek' : 'Pantolon',
          'categoryId': k,
          'color': 'Mavi',
          'style': 'Günlük',
          'season': 'Kış',
        });
      }
      final repo = KombinRepository(
        ApiKiyafetRepository(api),
        hesap.id,
        PaylasimServisi(api),
      );
      final parcalar = await repo.secenekler();
      expect(parcalar.length, greaterThanOrEqualTo(2));
      await repo.kaydet(
        ad: 'Kış günü',
        aciklama: 'Test',
        parcalar: parcalar.take(2).toList(),
      );
      final kayit = (await repo.listele()).first;
      expect((await repo.getir(kayit.id)).items.length, 2);
      expect((await servis.kombinler()).first.id, kayit.id);
      await repo.kaydet(
        mevcut: kayit,
        ad: 'Kış gecesi',
        aciklama: '',
        parcalar: kayit.kiyafetler,
      );
      expect((await servis.kombinler()).first.ad, 'Kış gecesi');
      final yanit = await servis.sor('Günlük kombin öner', [], izin: false);
      expect(yanit.metin, isNotEmpty);
      expect(yanit.kaynak, 'local');
      final ilk = await servis.mesajYaz(
        null,
        'Günlük kombin öner',
        izin: false,
      );
      final kimlik = ilk.sohbet.id;
      expect((await servis.arsiv()).first.id, kimlik);
      await servis.mesajYaz(kimlik, 'Başka bir öneri ver', izin: false);
      expect((await servis.sohbetAc(kimlik)).length, 2);
      await servis.adlandir(kimlik, 'Kış önerileri');
      expect((await servis.arsiv()).first.ad, 'Kış önerileri');
      await servis.sohbetSil(kimlik);
      expect(await servis.arsiv(), isEmpty);
      debugPrint(
        'Sohbet oluşturma, devam, okuma, adlandırma ve silme başarılı',
      );
      expect(await servis.profilGetir(), isNull);
      final f = SecilenFotograf(
        baytlar: await File('tool/fixture.jpg').readAsBytes(),
        ad: 'test.jpg',
      );
      final olcu = {
        'heightCm': 175,
        'chestCm': 95,
        'waistCm': 80,
        'hipCm': 100,
      };
      await servis.profilKaydet(
        olcu,
        {'front': f, 'side': f, 'back': f},
        onay: true,
        mevcut: false,
        alanGuncelle: true,
        alan: const YuzAlani(3000, 1000, 2000, 2500),
      );
      expect((await servis.katalog()).profilli, isTrue);
      expect((await servis.profilGetir())!.alan!.x, 3000);
      expect(await servis.onFotograf(), isNotEmpty);

      await servis.profilKaydet(
        {...olcu, 'heightCm': 180},
        {},
        onay: true,
        mevcut: true,
        alanGuncelle: true,
      );
      expect((await servis.profilGetir())!.degerler['heightCm'], 180);
      expect((await servis.profilGetir())!.alan, isNull);
      debugPrint('Yüz alanı seçme ve temizleme başarılı');
      await servis.profilSil();
      expect(await servis.profilGetir(), isNull);
      final sosyal = SosyalRepository(PaylasimServisi(api), hesap);
      await api.postDosya(
        '/api/clothingitems/${parcalar.first.id}/image',
        alanAdi: 'file',
        baytlar: f.baytlar,
        dosyaAdi: 'test.jpg',
      );
      final secim = (await servis.katalog()).giysiler.firstWhere(
        (e) => e.id == parcalar.first.id,
      );
      final deneme = await servis.baslat(secim, f, onay: true);
      var son = deneme;
      for (var i = 0; i < 30 && son.bekliyor; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 300));
        son = (await servis.denemeler()).firstWhere((d) => d.id == deneme.id);
      }
      expect(son.durum, 'Failed');
      expect(son.hata, isNotEmpty);
      expect((await denetim.ac('/api/tryon/${son.id}/3d')).statusCode, 404);
      await servis.sil(son);
      debugPrint(
        'Kapalı sağlayıcı kontrollü hata ve geçersiz 3D erişimi doğrulandı',
      );
      await sosyal.paylas(kayit, 'Günlük $n');
      final p = (await sosyal.akis(1)).kayitlar.first;
      expect(p.caption, 'Günlük $n');
      final detay = await sosyal.getir(p.id);
      expect(detay.parcalar.length, 2);
      final kapak = detay.parcalar.firstWhere((e) => e.fotograf);
      expect(await api.sosyalResim(p.id, kapak.id), isNotEmpty);
      await sosyal.begeniyiDegistir(p);
      final begeni = await sosyal.getir(p.id);
      expect(begeni.myLike, isNotNull);
      await sosyal.begeniyiDegistir(begeni);
      expect((await sosyal.getir(p.id)).myLike, isNull);
      await sosyal.yorumYaz(p.id, 'Harika');
      final yorum = (await sosyal.yorumlar(p.id, 1)).kayitlar.single;
      expect(yorum.text, 'Harika');
      await sosyal.yorumSil(yorum);
      expect((await sosyal.yorumlar(p.id, 1)).kayitlar, isEmpty);
      await sosyal.sil(p);
      debugPrint('Paylaşım, fotoğraf, beğeni, yorum ve silme başarılı');
      await repo.sil(kayit);
      expect(
        (await servis.kombinler()).where((k) => k.id == kayit.id),
        isEmpty,
      );
    },
    timeout: const Timeout(Duration(minutes: 2)),
  );
}

class _Web extends http.BaseClient {
  final ic = http.Client();
  String? oturum;
  @override
  Future<http.StreamedResponse> send(http.BaseRequest r) {
    oturum = r.headers['Cookie'];
    return ic.send(r);
  }

  Future<http.StreamedResponse> ac(String yol) async {
    final r = http.Request('GET', Uri.parse('http://127.0.0.1:51987$yol'))
      ..followRedirects = false;
    r.headers['Cookie'] = oturum!;
    final sonuc = await ic.send(r);
    await sonuc.stream.drain<void>();
    return sonuc;
  }

  @override
  void close() => ic.close();
}
