import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/fotograf_secici.dart';
import 'package:digital_gardrop_mobile/services/studyo_servisi.dart';

void main() {
  const id = '12345678-1234-1234-1234-123456789abc';
  final piece = {
    'id': 7,
    'name': 'Gömlek',
    'category': 'Üst Giyim',
    'imageUrl': '/uploads/clothing/1/test.jpg',
  };
  final row = {
    'id': id,
    'title': 'Gömlek',
    'status': 'Pending',
    'clothingItemId': 7,
    'createdAt': '2026-12-20T10:00:00Z',
  };
  http.Response json(Object x, [int code = 200]) => http.Response(
    jsonEncode(x),
    code,
    headers: {'content-type': 'application/json'},
  );
  test('Katalog, multipart onayı, antiforgery ve sonuç durumu', () async {
    final api = ApiClient(
      tabanAdres: 'http://localhost:5038',
      client: MockClient((r) async {
        switch (r.url.path) {
          case '/api/tryon/catalog':
            return json({
              'configured': true,
              'clothes': [
                {
                  'id': 7,
                  'name': 'Gömlek',
                  'available': true,
                  'items': [piece],
                },
              ],
              'outfits': [],
            });
          case '/api/clothingitems/antiforgery-token':
            return json({'requestToken': 'token'});
          case '/api/tryon':
            if (r.method == 'GET') return json([row]);
            expect(
              r.headers['RequestVerificationToken'] ??
                  r.headers['requestverificationtoken'],
              'token',
            );
            expect(r.body, contains('name="consent"'));
            expect(r.body, contains('name="clothingItemId"'));
            expect(r.body, contains('name="photo"'));
            return json(row, 202);
          default:
            return http.Response('', 404);
        }
      }),
    );
    final s = StudyoServisi(api);
    final k = await s.katalog();
    expect(
      k.giysiler.single.parcalar.single.imageUrl,
      'http://localhost:5038/uploads/clothing/1/test.jpg',
    );
    final f = SecilenFotograf(
      baytlar: Uint8List.fromList([1, 2, 3]),
      ad: 'test.jpg',
    );
    await expectLater(
      s.baslat(k.giysiler.single, f, onay: false),
      throwsA(isA<ApiException>()),
    );
    expect((await s.baslat(k.giysiler.single, f, onay: true)).bekliyor, isTrue);
    expect((await s.denemeler()).single.id, id);
    api.kapat();
  });
  test('10 parçalı kombin seçilebilir, eksik fotoğraf nedeni okunur', () async {
    final api = ApiClient(
      tabanAdres: 'http://localhost:5038',
      client: MockClient(
        (_) async => json({
          'configured': true,
          'maxPieces': 10,
          'clothes': [],
          'outfits': [
            {
              'id': 1,
              'name': 'Büyük kombin',
              'available': true,
              'items': List.generate(10, (i) => {...piece, 'id': i + 1}),
            },
            {
              'id': 2,
              'name': 'Eksik kombin',
              'available': false,
              'unavailableReason': 'Gömlek: Fotoğraf eklenmemiş.',
              'items': [piece],
            },
          ],
        }),
      ),
    );
    final katalog = await StudyoServisi(api).katalog();
    expect(katalog.kombinler.first.uygun, isTrue);
    expect(katalog.kombinler.first.parcalar.length, 10);
    expect(katalog.kombinler.last.uygun, isFalse);
    expect(katalog.kombinler.last.uygunsuzluk, contains('Gömlek'));
    api.kapat();
  });
  test('Yetkisiz ve ağ hatası kontrollü iletilir', () async {
    final api = ApiClient(
      tabanAdres: 'http://localhost:5038',
      client: MockClient((_) async => http.Response('', 401)),
    );
    await expectLater(
      StudyoServisi(api).denemeler(),
      throwsA(
        isA<ApiException>().having((e) => e.tur, 'tür', ApiHataTuru.yetkisiz),
      ),
    );
    api.kapat();
    final offline = ApiClient(
      tabanAdres: 'http://localhost:5038',
      client: MockClient((_) async {
        throw http.ClientException('offline');
      }),
    );
    await expectLater(
      StudyoServisi(offline).katalog(),
      throwsA(
        isA<ApiException>().having((e) => e.tur, 'tür', ApiHataTuru.baglanti),
      ),
    );
    offline.kapat();
  });
}
