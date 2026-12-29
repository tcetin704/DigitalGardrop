import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/logic/form_dogrulama.dart';
import 'package:digital_gardrop_mobile/models/outfit.dart';
import 'package:digital_gardrop_mobile/models/post.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/api_exception.dart';
import 'package:digital_gardrop_mobile/services/kiyafet_repository.dart';
import 'package:digital_gardrop_mobile/services/kombin_repository.dart';
import 'package:digital_gardrop_mobile/services/sosyal_repository.dart';

import 'hafta7_destek.dart';

Matcher hata(ApiHataTuru tur) =>
    throwsA(isA<ApiException>().having((e) => e.tur, 'tür', tur));

void main() {
  test('Giriş ekranına 302 yönlendirmesi açık oturumu sonlandırır', () async {
    final api = ApiClient(
      client: MockClient(
        (r) async => r.url.path == '/login'
            ? http.Response(
                '{}',
                200,
                headers: {'set-cookie': 'DigitalGardrop.Identity=acik'},
              )
            : http.Response(
                '',
                302,
                headers: {
                  'location': '/Account/Login?ReturnUrl=%2Fapi%2Fposts',
                },
              ),
      ),
    );
    await api.postJsonOturumsuz('/login', {});
    await expectLater(
      api.getJson('/api/posts'),
      hata(ApiHataTuru.oturumSuresiDoldu),
    );
    expect(api.oturumVar, isFalse);
  });
  test(
    'Eşzamanlı GET bir kez gönderilir, sonraki yenileme sunucuya gider',
    () async {
      int adet = 0;
      final api = ApiClient(
        client: MockClient((r) async => yanit({'sayi': ++adet})),
      );
      final ilk = api.getJson('/api/outfits');
      final ikinci = api.getJson('/api/outfits');
      expect(await ilk, await ikinci);
      expect(adet, 1);
      await api.getJson('/api/outfits');
      expect(adet, 2);
    },
  );

  test('Çerezi de silen 401 oturumu kapatır ve bir kez bildirir', () async {
    int bildirim = 0;
    final api = ApiClient(
      client: MockClient(
        (r) async => r.url.path == '/login'
            ? http.Response(
                '{}',
                200,
                headers: {'set-cookie': 'DigitalGardrop.Identity=acik'},
              )
            : http.Response(
                '',
                401,
                headers: {'set-cookie': 'DigitalGardrop.Identity=; Max-Age=0'},
              ),
      ),
    );
    api.oturumSuresiDoldu = () => bildirim++;
    await api.postJsonOturumsuz('/login', {});
    await expectLater(
      api.getJson('/api/posts'),
      hata(ApiHataTuru.oturumSuresiDoldu),
    );
    expect(api.oturumVar, isFalse);
    expect(bildirim, 1);
  });

  test('Gönderi, kombin, parça, beğeni ve yorum JSON dönüşümü', () {
    final p = gonderi(begendi: true);
    expect(Post.fromJson(p.toJson()).toJson(), p.toJson());
    expect(Comment.fromJson(yorum.toJson()).toJson(), yorum.toJson());
    expect(
      () => Outfit.fromJson({...kombin.toJson(), 'id': 1.2}),
      throwsFormatException,
    );
    expect(
      () => Post.fromJson({
        ...p.toJson(),
        'myLike': {'userId': 1, 'postId': 11},
      }),
      throwsFormatException,
    );
    expect(
      () => Outfit.fromJson({
        ...kombin.toJson(),
        'items': [kombin.items.first.toJson(), kombin.items.first.toJson()],
      }),
      throwsFormatException,
    );
  });

  test('Ad, parça ve metin sınırları', () {
    expect(kombinAdiDogrula(' a '), isNotNull);
    expect(kombinAdiDogrula('a' * 80), isNull);
    expect(kombinAdiDogrula('a' * 81), isNotNull);
    expect(aciklamaDogrula('b' * 501), isNotNull);
    expect(yorumDogrula('  '), isNotNull);
    expect(yorumDogrula('ş' * 500), isNull);
    expect(yorumDogrula('c' * 501), isNotNull);
    expect(parcalariDogrula([1, 1]), isNotNull);
    expect(parcalariDogrula([1, 2, 1]), isNotNull);
  });

  test('Aynı parçalar iki ayrı oturumluk kombinde saklanır', () async {
    final repo = KombinRepository(OrnekVeriRepository(), 1, null);
    for (final ad in ['Okul', 'Hafta sonu']) {
      await repo.kaydet(ad: ad, aciklama: '', parcalar: kombin.kiyafetler);
    }
    expect(await repo.listele(), hasLength(2));
    await repo.sil(await repo.getir(1));
    expect((await repo.getir(2)).items, hasLength(2));
  });

  test('Kombin CRUD gövdesi, token ve göreli fotoğraf', () async {
    final istekler = <http.Request>[];
    final api = servis((r) async {
      istekler.add(r);
      if (r.method == 'GET') {
        return yanit(r.url.path.endsWith('/9') ? kombin : [kombin]);
      }
      expect(r.headers[ApiClient.antiforgeryBaslikAdi], 'token');
      return http.Response('', 204);
    });
    final repo = KombinRepository(OrnekVeriRepository(), 1, api);
    expect(
      (await repo.listele()).single.kiyafetler.first.imageUrl,
      'https://test.invalid/uploads/1.png',
    );
    final k = await repo.getir(9);
    for (final mevcut in [null, k]) {
      await repo.kaydet(
        mevcut: mevcut,
        ad: ' Okul ',
        aciklama: ' Yaz ',
        parcalar: k.kiyafetler,
      );
      expect(jsonDecode(istekler.last.body), {
        'name': 'Okul',
        'description': 'Yaz',
        'itemIds': [1, 2],
      });
    }
    await repo.sil(k);
    expect(istekler.map((r) => '${r.method} ${r.url.path}'), [
      'GET /api/outfits',
      'GET /api/outfits/9',
      'POST /api/outfits',
      'PUT /api/outfits/9',
      'DELETE /api/outfits/9',
    ]);
  });

  test('Paylaş, düzenle, beğen, geri al, yorum yaz, sil', () async {
    final talepler = <http.Request>[];
    final repo = SosyalRepository(
      servis((r) async {
        expect(r.headers[ApiClient.antiforgeryBaslikAdi], 'token');
        talepler.add(r);
        return http.Response('', 204);
      }),
      hesap,
    );
    final p = gonderi();
    await repo.paylas(kombin, ' Yaz ');
    await repo.duzenle(p, 'Bahar');
    await repo.begeniyiDegistir(p);
    await repo.begeniyiDegistir(gonderi(begendi: true));
    await repo.yorumYaz(7, ' Harika ');
    await repo.yorumSil(yorum);
    await repo.sil(p);
    expect(talepler.map((r) => '${r.method} ${r.url.path}'), [
      'POST /api/posts',
      'PUT /api/posts/7',
      'PUT /api/posts/7/like',
      'DELETE /api/posts/7/like',
      'POST /api/posts/7/comments',
      'DELETE /api/posts/7/comments/6',
      'DELETE /api/posts/7',
    ]);
    expect(jsonDecode(talepler[0].body), {'outfitId': 9, 'text': 'Yaz'});
    expect(jsonDecode(talepler[1].body), {'caption': 'Bahar'});
    expect(jsonDecode(talepler[4].body), {'text': 'Harika'});
  });

  test(
    'Başkasının içeriğine ve yönetim listesine erişim istekten önce durur',
    () async {
      final api = servis((r) async => fail('İstek beklenmiyor'));
      final repo = SosyalRepository(api, admin);
      final normal = SosyalRepository(api, hesap);
      final yasak = hata(ApiHataTuru.yasak);
      await expectLater(repo.duzenle(gonderi(), 'Test'), yasak);
      await expectLater(repo.paylas(kombin, 'Test'), yasak);
      await expectLater(normal.akis(1, moderasyon: true), yasak);
      await expectLater(
        normal.yorumSil(Comment.fromJson({...yorum.toJson(), 'userId': 2})),
        yasak,
      );
      await expectLater(
        normal.sil(
          Post(
            id: 7,
            userId: 3,
            displayName: 'Cem',
            outfit: kombin,
            caption: '',
            likeCount: 0,
            commentCount: 0,
          ),
        ),
        yasak,
      );
      await expectLater(
        normal.yorumYaz(7, 'x' * 501),
        hata(ApiHataTuru.dogrulama),
      );
      final k = KombinRepository(
        OrnekVeriRepository(kiyafetler: kombin.kiyafetler),
        2,
        api,
      );
      expect(await k.secenekler(), isEmpty);
      await expectLater(
        k.kaydet(ad: 'Kış', aciklama: '', parcalar: kombin.kiyafetler),
        yasak,
      );
      await expectLater(k.sil(kombin), yasak);
    },
  );

  test('Admin sayfalı moderasyon listesi ve kaldırma', () async {
    final yollar = <String>[];
    final repo = SosyalRepository(
      servis((r) async {
        yollar.add(r.url.toString().split('.invalid').last);
        return r.method == 'GET'
            ? sayfa([gonderi()], devam: true)
            : http.Response('', 204);
      }),
      admin,
    );
    expect((await repo.akis(2, moderasyon: true)).devamiVar, isTrue);
    await repo.sil(gonderi());
    await repo.yorumSil(yorum);
    expect(yollar, [
      '/api/admin/posts?page=2&pageSize=20',
      '/api/posts/7',
      '/api/posts/7/comments/6',
    ]);
  });

  test('Ağ kesintisi, 403, 404 ve geçersiz sayfa başarıya dönüşmez', () async {
    final repo = SosyalRepository(
      servis((r) async {
        if (r.method == 'DELETE') return yanit({}, 403);
        if (r.url.queryParameters.containsKey('page') &&
            r.url.path.endsWith('/7')) {
          throw http.ClientException('Kesildi');
        }
        if (r.url.path.endsWith('/7')) return yanit({}, 404);
        return sayfa([], devam: true);
      }),
      hesap,
    );
    await expectLater(repo.akis(1), hata(ApiHataTuru.gecersizVeri));
    await expectLater(repo.getir(7), hata(ApiHataTuru.bulunamadi));
    await expectLater(repo.yorumlar(7, 1), hata(ApiHataTuru.baglanti));
    await expectLater(repo.sil(gonderi()), hata(ApiHataTuru.yasak));
  });

  test('400 ayrıntısı varsa yorum otomatik tekrarlanmaz', () async {
    int sayi = 0;
    final repo = SosyalRepository(
      servis((r) async {
        sayi++;
        return yanit({'detail': 'Geçersiz yorum'}, 400);
      }),
      hesap,
    );
    await expectLater(repo.yorumYaz(7, 'Yorum'), hata(ApiHataTuru.dogrulama));
    expect(sayi, 1);
  });

  test('Çıkış öncesi gecikmiş yanıt oturumu yeniden açamaz', () async {
    final sonuc = Completer<http.Response>();
    final api = ApiClient(client: MockClient((_) => sonuc.future));
    final istek = api.getJson('/api/posts');
    api.oturumuKapat();
    sonuc.complete(
      http.Response(
        '{}',
        200,
        headers: {'set-cookie': 'DigitalGardrop.Identity=eski'},
      ),
    );
    await expectLater(istek, hata(ApiHataTuru.oturumSuresiDoldu));
    expect(api.oturumVar, isFalse);
  });
}
