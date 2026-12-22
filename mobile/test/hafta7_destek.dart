import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:digital_gardrop_mobile/models/hesap_bilgisi.dart';
import 'package:digital_gardrop_mobile/models/outfit.dart';
import 'package:digital_gardrop_mobile/models/post.dart';
import 'package:digital_gardrop_mobile/services/api_client.dart';
import 'package:digital_gardrop_mobile/services/paylasim_servisi.dart';

const hesap = HesapBilgisi(id: 1, ad: 'Ada', eposta: 'ada@example.org');
const admin = HesapBilgisi(
  id: 2,
  ad: 'Can',
  eposta: 'can@example.org',
  roller: ['Admin'],
);
final kombin = Outfit.fromJson({
  'id': 9,
  'userId': 1,
  'name': 'Yazlık',
  'description': 'Yaz için',
  'items': [
    for (final i in [1, 2])
      {
        'clothingItemId': i,
        'clothingItem': {
          'id': i,
          'name': 'Parça $i',
          'userId': 1,
          'imageUrl': '/uploads/$i.png',
        },
      },
  ],
});
Post gonderi({int id = 7, bool begendi = false, int yorumSayisi = 1}) => Post(
  id: id,
  userId: 1,
  displayName: 'Ada',
  outfit: kombin,
  caption: 'Günlük',
  likeCount: begendi ? 1 : 0,
  commentCount: yorumSayisi,
  myLike: begendi ? Like(postId: id, userId: 1) : null,
);
const yorum = Comment(
  id: 6,
  postId: 7,
  userId: 1,
  displayName: 'Ada',
  text: 'Çok güzel',
);

http.Response yanit(Object veri, [int kod = 200]) =>
    http.Response.bytes(utf8.encode(jsonEncode(veri)), kod);
http.Response sayfa(List<Object> liste, {bool devam = false}) =>
    yanit({'items': liste, 'hasNext': devam});
PaylasimServisi servis(Future<http.Response> Function(http.Request) islem) {
  final istemci = MockClient((r) async {
    if (r.url.path.endsWith('/antiforgery-token')) {
      return yanit({'requestToken': 'token'});
    }
    return islem(r);
  });
  return PaylasimServisi(
    ApiClient(client: istemci, tabanAdres: 'https://test.invalid'),
  );
}
