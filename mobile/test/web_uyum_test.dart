import 'dart:convert';

import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/studyo_servisi.dart';
import 'package:digital_gardrop_mobile/screens/studyo_sayfasi.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const id = 'a0f38814-96f7-4210-9bb1-51c670b93127';
  const ozet = {
    'id': id,
    'title': 'Seyahat',
    'updatedAt': '2026-12-01T10:00:00Z',
  };
  const yanit = {
    'source': 'local',
    'message': 'Ceket giy',
    'intent': 'advice',
    'warnings': [],
    'items': [],
  };
  ApiClient api(Object Function(http.Request r) cevap) {
    final a = ApiClient(
      tabanAdres: 'http://localhost:5038',
      client: MockClient((r) async {
        final veri = r.url.path.endsWith('antiforgery-token')
            ? {'requestToken': 'test'}
            : cevap(r);
        if (veri is http.Response) return veri;
        return http.Response.bytes(
          utf8.encode(jsonEncode(veri)),
          200,
          headers: {'content-type': 'application/json'},
        );
      }),
    );
    addTearDown(a.kapat);
    return a;
  }

  test('Yüz alanı sunucunun on binde bir ölçüsüyle sınırlıdır', () {
    expect(const YuzAlani(0, 0, 200, 200).gecerli, isTrue);
    expect(const YuzAlani(2000, 3500, 8000, 6500).gecerli, isTrue);
    for (final a in [
      const YuzAlani(-1, 1, 200, 200),
      const YuzAlani(0, 0, 199, 500),
      const YuzAlani(2001, 0, 8000, 600),
      const YuzAlani(0, 0, 600, 6501),
    ]) {
      expect(a.gecerli, isFalse);
    }
  });
  test('Kimlik hatası ve fazla uzun başlık sunucuya ulaşmaz', () async {
    final s = StudyoServisi(api((_) => fail('İstek beklenmiyor')));
    await expectLater(s.sohbetAc('../x'), throwsA(isA<ApiException>()));
    await expectLater(s.adlandir(id, 'x' * 81), throwsA(isA<ApiException>()));
    await expectLater(
      s.mesajYaz(null, ' ', izin: false),
      throwsA(isA<ApiException>()),
    );
  });
  test('Arşivde beklenmeyen konuşma kimliği reddedilir', () async {
    final s = StudyoServisi(api((_) => {'id': 'yanlis', 'exchanges': []}));
    await expectLater(s.sohbetAc(id), throwsA(isA<ApiException>()));
  });
  test('WebKit için yalnızca izinli yollar ve oturum kullanılır', () async {
    final a = api((_) => fail('Ağ çağrısı beklenmiyor'));
    await expectLater(
      a.iosEkrani('/TryOn/Podium'),
      throwsA(
        isA<ApiException>().having((e) => e.tur, 'tür', ApiHataTuru.yetkisiz),
      ),
    );
    await expectLater(
      a.iosEkrani('https://example.org'),
      throwsA(
        isA<ApiException>().having((e) => e.tur, 'tür', ApiHataTuru.yasak),
      ),
    );
  });
  testWidgets(
    'Arşiv açılınca AI izni sıfırlanır ve yanıt doğru sohbete gider',
    (t) async {
      int gonderi = 0;
      final s = StudyoServisi(
        api((r) {
          final path = r.url.path;
          if (r.method == 'GET' && path.endsWith('/conversations')) {
            return [ozet];
          }
          if (r.method == 'GET' && path.endsWith(id)) {
            return {
              ...ozet,
              'exchanges': [
                {'message': 'Seyahatte ne giyeyim?', 'answer': yanit},
              ],
            };
          }
          expect(path, '/api/styleassistant/conversations/$id/messages');
          expect(jsonDecode(r.body), {
            'message': 'Başka?',
            'allowExternalAi': false,
          });
          gonderi++;
          return {
            'conversation': ozet,
            'answer': {...yanit, 'message': 'Kazak giy'},
          };
        }),
      );
      await t.pumpWidget(
        MaterialApp(
          home: StudyoSayfasi(servis: s, gardirobuAc: () {}),
        ),
      );
      await t.tap(find.text('Stil asistanı'));
      await t.pumpAndSettle();
      await t.tap(find.text('OpenAI kullanımına izin ver'));
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Sohbet arşivi'));
      await t.pumpAndSettle();
      await t.tap(find.text('Seyahat'));
      await t.pumpAndSettle();
      expect(find.text('Ceket giy'), findsOneWidget);
      await t.enterText(find.byType(TextField), 'Başka?');
      await t.tap(find.byIcon(Icons.send));
      await t.pumpAndSettle();
      expect(gonderi, 1);
      expect(find.text('Kazak giy'), findsOneWidget);
    },
  );
  testWidgets('Podyum iOS kanalına yerel görüntüleyiciyle açılır', (t) async {
    const kanal = MethodChannel('digitalgardrop/ios');
    final mesajci =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    Map? arg;
    mesajci.setMockMethodCallHandler(kanal, (call) async {
      arg = call.arguments as Map;
      return 'ok';
    });
    addTearDown(() => mesajci.setMockMethodCallHandler(kanal, null));
    final a = api(
      (_) => http.Response(
        '{}',
        200,
        headers: {
          'set-cookie': 'DigitalGardrop.Identity=test; HttpOnly; Path=/',
        },
      ),
    );
    await a.postJsonOturumsuz('/api/account/login', {});
    await t.runAsync(() => a.iosEkrani('/TryOn/Podium'));
    expect(arg?['adres'], 'http://localhost:5038/TryOn/Podium');
    expect(arg?['viewer'], contains('model-viewer'));
    expect(arg?['oturum'], 'test');
  });
}
