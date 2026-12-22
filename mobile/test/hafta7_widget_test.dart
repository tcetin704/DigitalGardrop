import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:digital_gardrop_mobile/main.dart';
import 'package:digital_gardrop_mobile/screens/kombin_sayfasi.dart';
import 'package:digital_gardrop_mobile/screens/paylasim_sayfasi.dart';
import 'package:digital_gardrop_mobile/screens/sosyal_akis_sayfasi.dart';
import 'package:digital_gardrop_mobile/services/kiyafet_repository.dart';
import 'package:digital_gardrop_mobile/services/kombin_repository.dart';
import 'package:digital_gardrop_mobile/services/sosyal_repository.dart';

import 'package:digital_gardrop_mobile/services/oturum_servisi.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';

import 'hafta7_destek.dart';

Future<void> dokun(WidgetTester t, Finder f) async {
  await t.ensureVisible(f);
  await t.pumpAndSettle();
  await t.tap(f);
  await t.pumpAndSettle();
}

Future<void> ac(WidgetTester t, Widget w) async {
  await t.pumpWidget(MaterialApp(home: w));
  await t.pumpAndSettle();
}

void main() {
  testWidgets(
    'Girişten kombin detayına, paylaşıma ve akışa aynı oturumla geçilir',
    (t) async {
      final bilgi = {
        'id': 1,
        'email': hesap.eposta,
        'displayName': hesap.ad,
        'roles': ['User'],
      };
      bool paylasildi = false;
      final api = servis((r) async {
        if (r.url.path == '/api/account/login') {
          return http.Response(
            jsonEncode(bilgi),
            200,
            headers: {'set-cookie': '${ApiClient.oturumCerezAdi}=oturum'},
          );
        }
        expect(r.headers['cookie'], '${ApiClient.oturumCerezAdi}=oturum');
        switch (r.url.path) {
          case '/api/account/me':
            return yanit(bilgi);
          case '/api/clothingitems':
            return yanit(kombin.kiyafetler);
          case '/api/outfits':
            return yanit([kombin]);
          case '/api/outfits/9':
            return yanit(kombin);
          case '/api/posts':
            if (r.method == 'POST') {
              paylasildi = true;
              return yanit(gonderi(), 201);
            }
            return sayfa([if (paylasildi) gonderi()]);
          default:
            fail('Beklenmeyen istek ${r.url}');
        }
      });
      final oturum = OturumServisi(api.api);
      await oturum.girisYap(eposta: hesap.eposta, sifre: 'deneme');
      await t.pumpWidget(
        DigitalGardropApp(
          oturum: oturum,
          paylasim: api,
          repository: ApiKiyafetRepository(api.api),
        ),
      );
      await t.pumpAndSettle();
      expect(find.text('Merhaba, Ada!'), findsOneWidget);
      expect(find.textContaining('Demo Kullanıcı'), findsNothing);
      expect(find.text('Yönetim'), findsNothing);
      await dokun(t, find.text('Kombinlerim'));
      await dokun(t, find.text('Yazlık'));
      await dokun(t, find.text('Kombini paylaş'));
      await dokun(t, find.text('Paylaş'));
      expect(paylasildi, isTrue);
      await t.pageBack();
      await t.pumpAndSettle();
      await t.pageBack();
      await t.pumpAndSettle();
      await dokun(t, find.text('Sosyal akış'));
      expect(find.text('Günlük'), findsOneWidget);
    },
  );

  testWidgets('Örnek modda taslak oluştur, filtrele, düzenle, sil, paylaşma', (
    t,
  ) async {
    await t.pumpWidget(const DigitalGardropApp());
    await dokun(t, find.byKey(const Key('ornekVeriModuButonu')));
    expect(find.text('Sosyal akış'), findsNothing);
    await dokun(t, find.text('Kombin taslakları'));
    await dokun(t, find.text('Taslak oluştur'));
    await dokun(t, find.text('Taslağı kaydet'));
    expect(find.text('En az iki farklı kıyafet seç.'), findsOneWidget);
    await t.enterText(find.byType(TextFormField).first, 'Ofis');
    await t.scrollUntilVisible(
      find.byKey(const ValueKey('parca-1')),
      100,
      scrollable: find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await dokun(t, find.byKey(const ValueKey('parca-1')));
    await dokun(t, find.widgetWithText(ChoiceChip, 'Alt Giyim'));
    expect(find.byKey(const ValueKey('parca-1')), findsNothing);
    await dokun(t, find.byKey(const ValueKey('parca-2')));
    expect(find.text('Ön izleme • 2 parça'), findsOneWidget);
    await dokun(t, find.text('Taslağı kaydet'));
    await dokun(t, find.text('Ofis'));
    expect(find.text('Kombini paylaş'), findsNothing);
    await dokun(t, find.text('Düzenle'));
    await t.enterText(find.byType(TextFormField).first, 'Hafta sonu');
    await dokun(t, find.text('Taslağı kaydet'));
    expect(find.text('Hafta sonu'), findsOneWidget);
    await dokun(t, find.text('Sil'));
    await dokun(t, find.widgetWithText(FilledButton, 'Sil'));
    expect(find.textContaining('Henüz kombin yok'), findsOneWidget);
  });

  testWidgets('API kaydı çift tıklanmaz ve hata seçimleri silmez', (t) async {
    final yanitBekle = Completer<http.Response>();
    int adet = 0;
    final repo = KombinRepository(
      OrnekVeriRepository(),
      1,
      servis((r) async {
        adet++;
        expect(jsonDecode(r.body)['clothingItemIds'], [1, 2]);
        return yanitBekle.future;
      }),
    );
    await ac(t, KombinFormSayfasi(repository: repo));
    await t.enterText(find.byType(TextFormField).first, 'Deniz');
    for (final i in [1, 2]) {
      final parca = find.byKey(ValueKey('parca-$i'));
      await t.scrollUntilVisible(
        parca,
        120,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await dokun(t, parca);
    }
    await t.tap(find.text('Kaydet'));
    await t.tap(find.text('Kaydet'));
    await t.pump();
    expect(adet, 1);
    yanitBekle.complete(
      yanit({
        'errors': {
          'Name': ['Ad kullanılmış.'],
        },
      }, 400),
    );
    await t.pumpAndSettle();
    expect(find.text('Ad kullanılmış.'), findsOneWidget);
    await t.drag(find.byType(CustomScrollView), const Offset(0, 900));
    await t.pumpAndSettle();
    expect(find.text('Ön izleme • 2 parça'), findsOneWidget);
  });

  testWidgets('Paylaşım formu doğru kombini gönderir ve 404 başarı sayılmaz', (
    t,
  ) async {
    final repo = SosyalRepository(
      servis((r) async {
        expect(jsonDecode(r.body), {'outfitId': 9, 'caption': 'Kış'});
        return yanit({}, 404);
      }),
      hesap,
    );
    await ac(t, PaylasimSayfasi(sosyal: repo, kombin: kombin));
    await t.enterText(find.byType(TextFormField), 'Kış');
    await dokun(t, find.text('Paylaş'));
    expect(find.textContaining('API işlemini desteklemiyor'), findsOneWidget);
    expect(find.text('Kış'), findsOneWidget);
  });

  testWidgets(
    'Bağlantı kesilince tekrar dene ve sonraki sayfada tekrarları ayıkla',
    (t) async {
      int adet = 0;
      final repo = SosyalRepository(
        servis((r) async {
          if (++adet == 1) throw http.ClientException('Kesildi');
          if (r.url.queryParameters['page'] == '1') {
            return sayfa([gonderi()], devam: true);
          }
          return sayfa([gonderi(), gonderi(id: 8)]);
        }),
        hesap,
      );
      await ac(t, SosyalAkisSayfasi(sosyal: repo));
      await dokun(t, find.text('Tekrar dene'));
      await dokun(t, find.text('Daha fazla göster'));
      expect(find.text('Yazlık'), findsNWidgets(2));
      expect(adet, 3);
    },
  );

  testWidgets(
    'Gönderi detayı beğeni ve yorum değişikliklerini yeniden yükler',
    (t) async {
      bool favori = false, yazildi = false;
      final repo = SosyalRepository(
        servis((r) async {
          if (r.url.path.endsWith('like')) {
            favori = r.method == 'POST';
          } else if (r.method == 'POST') {
            expect(jsonDecode(r.body)['text'], yorum.text);
            yazildi = true;
          } else if (r.method == 'DELETE') {
            yazildi = false;
          } else if (r.url.path.endsWith('comments')) {
            return sayfa([if (yazildi) yorum]);
          } else {
            return yanit(
              gonderi(begendi: favori, yorumSayisi: yazildi ? 1 : 0),
            );
          }
          return http.Response('', 204);
        }),
        hesap,
      );
      await ac(t, GonderiDetaySayfasi(sosyal: repo, id: 7));
      await dokun(t, find.text('Beğen'));
      expect(find.text('1 beğeni'), findsOneWidget);
      await dokun(t, find.text('Beğeniyi kaldır'));
      expect(find.text('0 beğeni'), findsOneWidget);
      await dokun(t, find.byTooltip('Yorumu gönder'));
      expect(find.text('Yorum boş olamaz.'), findsOneWidget);
      await t.enterText(find.byType(TextFormField), yorum.text);
      await dokun(t, find.byTooltip('Yorumu gönder'));
      expect(find.text(yorum.text), findsOneWidget);
      await dokun(t, find.byTooltip('Yorumu sil'));
      await dokun(t, find.text('Sil'));
      expect(find.text('Henüz yorum yok.'), findsOneWidget);
    },
  );

  testWidgets(
    'Admin başkasının gönderisini ve yorumunu kaldırabilir, düzenleyemez',
    (t) async {
      final repo = SosyalRepository(
        servis(
          (r) async => r.url.path.endsWith('comments')
              ? sayfa([yorum])
              : yanit(gonderi()),
        ),
        admin,
      );
      await ac(t, GonderiDetaySayfasi(sosyal: repo, id: 7));
      expect(find.text('Düzenle'), findsNothing);
      expect(find.text('Gönderiyi sil'), findsOneWidget);
      expect(find.byTooltip('Yorumu sil'), findsOneWidget);
    },
  );
}
