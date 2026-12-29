import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/screens/deneme_profili_sayfasi.dart';
import 'package:digital_gardrop_mobile/screens/studyo_sayfasi.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/fotograf_secici.dart';
import 'package:digital_gardrop_mobile/services/studyo_servisi.dart';

void main() {
  const olcu = {'heightCm': 170, 'chestCm': 90, 'waistCm': 70, 'hipCm': 98};
  final foto = SecilenFotograf(
    baytlar: Uint8List.fromList([1, 2, 3]),
    ad: 'ozel-ad.jpg',
  );
  const parca = {'id': 3, 'name': 'Ceket'};
  const katalog = {
    'configured': true,
    'hasProfile': true,
    'clothes': [
      {
        'id': 3,
        'name': 'Ceket',
        'items': [parca],
        'available': true,
      },
    ],
    'outfits': [],
  };
  StudyoServisi servis(Object Function(http.Request r) yanit) {
    final api = ApiClient(
      tabanAdres: 'http://localhost:5038',
      client: MockClient((r) async {
        final sonuc = r.url.path.endsWith('antiforgery-token')
            ? {'requestToken': 'kontrol'}
            : yanit(r);
        return sonuc is http.Response
            ? sonuc
            : http.Response.bytes(
                utf8.encode(jsonEncode(sonuc)),
                200,
                headers: {'content-type': 'application/json'},
              );
      }),
    );
    addTearDown(api.kapat);
    return StudyoServisi(api);
  }

  test('Profil izni, ölçü sınırı ve üç açı birlikte doğrulanır', () async {
    final s = servis((_) => fail('Gönderilmemeli'));
    final uc = {'front': foto, 'side': foto, 'back': foto};
    for (final istek in [
      () => s.profilKaydet(olcu, uc, onay: false, mevcut: false),
      () => s.profilKaydet(olcu, {}, onay: true, mevcut: false),
      () => s.profilKaydet(olcu, {'front': foto}, onay: true, mevcut: true),
      () => s.profilKaydet(
        {...olcu, 'heightCm': 231},
        uc,
        onay: true,
        mevcut: false,
      ),
    ]) {
      await expectLater(istek(), throwsA(isA<ApiException>()));
    }
  });
  test(
    'Profil yüklemesinde dosya adları gizlenir, portre isteğe bağlıdır',
    () async {
      final s = servis((r) {
        expect(r.url.path, StudyoServisi.profilYolu);
        expect(r.headers['RequestVerificationToken'], 'kontrol');
        expect(r.body, isNot(contains(foto.ad)));
        for (final k in [
          'front',
          'side',
          'back',
          'face',
          'consent',
          ...olcu.keys,
        ]) {
          expect(r.body, contains('name="$k"'));
        }
        return {'configured': true};
      });
      await s.profilKaydet(
        olcu,
        {for (final k in StudyoServisi.acilar.keys) k: foto},
        onay: true,
        mevcut: false,
      );
    },
  );
  test(
    'Kayıtlı denemede yeniden izin gerekir ve fotoğraf gönderilmez',
    () async {
      var post = 0;
      final s = servis((r) {
        if (r.method == 'GET') return katalog;
        post++;
        expect(r.body, contains('name="useSavedProfile"'));
        expect(r.body, isNot(contains('filename=')));
        return {
          'id': '12345678-1234-1234-1234-123456789abc',
          'status': 'Pending',
          'title': 'Ceket',
          'clothingItemId': 3,
          'createdAt': '2026-12-01T10:00:00Z',
        };
      });
      final secim = (await s.katalog()).giysiler.single;
      await expectLater(
        s.baslat(secim, null, onay: false, profil: true),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        s.baslat(secim, foto, onay: true, profil: true),
        throwsA(isA<ApiException>()),
      );
      expect(
        (await s.baslat(secim, null, onay: true, profil: true)).bekliyor,
        isTrue,
      );
      expect(post, 1);
    },
  );
  test(
    'Hatalı profil verisi, kota ve bozuk ölçü kontrollü karşılanır',
    () async {
      for (final yanit in [
        http.Response('', 429),
        {'configured': true, ...olcu, 'hipCm': 999},
      ]) {
        await expectLater(
          servis((_) => yanit).profilGetir(),
          throwsA(isA<ApiException>()),
        );
      }
    },
  );
  testWidgets('Profil düzenleme onaysız başlamaz, silme iptal edilebilir', (
    t,
  ) async {
    final s = servis((r) {
      expect(r.method, 'GET');
      return {'configured': true, ...olcu};
    });
    await t.pumpWidget(MaterialApp(home: DenemeProfiliSayfasi(s)));
    await t.pumpAndSettle();
    expect(find.text('170'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
    await t.ensureVisible(find.text('Deneme profilini sil'));
    await t.pumpAndSettle();
    await t.tap(find.text('Deneme profilini sil'));
    await t.pumpAndSettle();
    await t.tap(find.text('Vazgeç'));
    await t.pumpAndSettle();
    expect(find.text('Kayıtlı profil'), findsOneWidget);
  });
  testWidgets('Servis kapalıyken arşiv okunur, yeni deneme engellenir', (
    t,
  ) async {
    final s = servis(
      (r) => r.url.path.endsWith('catalog')
          ? {...katalog, 'configured': false}
          : [],
    );
    await t.pumpWidget(
      MaterialApp(
        home: StudyoSayfasi(servis: s, gardirobuAc: () {}),
      ),
    );
    await t.tap(find.text('Sanal deneme'));
    await t.pumpAndSettle();
    expect(find.textContaining('Görsel servisi kapalı'), findsOneWidget);
    await t.drag(find.byType(ListView), const Offset(0, -400));
    await t.pumpAndSettle();
    expect(find.text('Henüz deneme yok.'), findsOneWidget);
    expect(t.widget<FilledButton>(find.byType(FilledButton)).onPressed, isNull);
  });
  testWidgets('Hava durumu ve yerel kaynak izin kapalıyken görünür', (t) async {
    final s = servis((r) {
      expect(jsonDecode(r.body)['allowExternalAi'], false);
      return {
        'message': 'Ceket giy',
        'source': 'local',
        'warnings': [],
        'intent': 'outfit',
        'items': [parca],
        'weather': {'location': 'Ankara', 'temperatureC': 8},
      };
    });
    await t.pumpWidget(
      MaterialApp(
        home: StudyoSayfasi(servis: s, gardirobuAc: () {}),
      ),
    );
    await t.tap(find.text('Stil asistanı'));
    await t.pumpAndSettle();
    await t.enterText(find.byType(TextField), 'Ankara hava durumuna göre öner');
    await t.tap(find.byIcon(Icons.send));
    await t.pumpAndSettle();
    expect(find.text('Stil önerisi'), findsOneWidget);
    expect(find.text('Ankara · 8 °C'), findsOneWidget);
  });

  testWidgets(
    'Kaydedilen öneri denemeye seçili gelir, otomatik gönderim olmaz',
    (t) async {
      final parcalar = [
        parca,
        {'id': 4, 'name': 'Pantolon'},
      ];
      final kombin = {
        'id': 9,
        'name': 'Akşam',
        'items': parcalar,
        'available': true,
      };
      var kayit = 0;
      final s = servis((r) {
        switch (r.url.path) {
          case '/api/styleassistant/chat':
            return {
              'message': 'İki parça',
              'source': 'local',
              'warnings': [],
              'intent': 'outfit',
              'items': parcalar,
            };
          case '/api/outfits':
            kayit++;
            expect(jsonDecode(r.body)['itemIds'], [3, 4]);
            return kombin;
          case '/api/tryon/catalog':
            return {
              ...katalog,
              'outfits': [kombin],
            };
          case '/api/tryon':
            expect(r.method, 'GET');
            return [];
          default:
            fail(r.url.path);
        }
      });
      await t.pumpWidget(
        MaterialApp(
          home: StudyoSayfasi(servis: s, gardirobuAc: () {}),
        ),
      );
      await t.tap(find.text('Stil asistanı'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextField), 'Kombin öner');
      await t.tap(find.byIcon(Icons.send));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Kombinlerime kaydet'));
      await t.pumpAndSettle();
      await t.tap(find.text('Kombinlerime kaydet'));
      await t.pumpAndSettle();
      await t.enterText(find.byType(TextFormField), 'Akşam');
      await t.tap(find.text('Kaydet'));
      await t.pumpAndSettle();
      await t.ensureVisible(find.text('Sanal denemede aç'));
      await t.pumpAndSettle();
      await t.tap(find.text('Sanal denemede aç'));
      await t.pumpAndSettle();
      expect(kayit, 1);
      expect(find.text('2 parça'), findsOneWidget);
      expect(find.text('Ceket'), findsOneWidget);
    },
  );
  test('Boş kıyafet veya aynı katalog kimliği uygulamayı çökertmez', () async {
    for (final veri in [
      [
        {'id': 3, 'name': 'Eksik', 'items': []},
      ],
      [...(katalog['clothes'] as List), ...(katalog['clothes'] as List)],
    ]) {
      final s = servis((_) => {...katalog, 'clothes': veri});
      await expectLater(s.katalog(), throwsA(isA<ApiException>()));
    }
  });
}
