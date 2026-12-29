import '../models/json_yardimcilari.dart';
import '../models/outfit.dart';
import '../models/post.dart';
import 'api_client.dart';
import 'api_exception.dart';

/// Önerilen 7. hafta sözleşmesi. Sunucudan onay gelmeden kayıt üretilmez.
class PaylasimServisi {
  PaylasimServisi(this.api);
  final ApiClient api;
  static const kombinler = '/api/outfits';
  static const gonderiler = '/api/posts';

  Future<T> _oku<T>(String yol, T Function(Object?) coz) async {
    try {
      return coz(await api.getJson(yol));
    } on FormatException catch (hata) {
      throw ApiException(ApiHataTuru.gecersizVeri, ayrinti: hata.message);
    }
  }

  Outfit _kombin(JsonNesnesi json) {
    final kombin = Outfit.fromJson(json);
    return Outfit(
      id: kombin.id,
      userId: kombin.userId,
      name: kombin.name,
      description: kombin.description,
      items: [
        for (final k in kombin.kiyafetler)
          OutfitItem(k.copyWith(imageUrl: api.gorselAdresiniCoz(k.imageUrl))),
      ],
    );
  }

  Post _gonderi(JsonNesnesi json) => Post.fromJson(json, kombinCoz: _kombin);

  // /api/outfits yalnız oturum sahibinin kayıtlarını, düz parça listesiyle döndürür.
  Outfit _kendiKombinim(JsonNesnesi j, int sahip) {
    if (j.containsKey('userId')) return _kombin(j);
    return _kombin({
      ...j,
      'userId': sahip,
      'items': listeOku(
        j['items'],
        (p) => {
          'clothingItemId': p['id'],
          'clothingItem': {...p, 'userId': p['userId'] ?? sahip},
        },
      ),
    });
  }

  Future<List<Outfit>> kombinListesi(int sahip) => _oku(
    kombinler,
    (json) => listeOku(json, (j) => _kendiKombinim(j, sahip)),
  );
  Future<Outfit> kombin(int id, int sahip) =>
      _oku('$kombinler/$id', (json) => _kendiKombinim(nesneOku(json), sahip));
  Future<void> kombinKaydet(int? id, JsonNesnesi veri) async {
    if (id == null) {
      await api.postJson(kombinler, veri);
    } else {
      await api.putJson('$kombinler/$id', veri);
    }
  }

  Future<void> kombinSil(int id) => api.deleteIstegi('$kombinler/$id');

  Future<Sayfa<T>> _sayfa<T>(
    String yol,
    int sayfa,
    T Function(JsonNesnesi) cevir,
  ) {
    if (sayfa < 1) throw const ApiException(ApiHataTuru.dogrulama);
    return _oku(
      '$yol?page=$sayfa&pageSize=20',
      (json) => Sayfa.fromJson(nesneOku(json), cevir),
    );
  }

  Future<Sayfa<Post>> akis(int sayfa, bool moderasyon, int bakan) {
    if (moderasyon) return _sayfa('/api/admin/posts', sayfa, _gonderi);
    if (sayfa < 1) throw const ApiException(ApiHataTuru.dogrulama);
    return _oku('$gonderiler?page=$sayfa&pageSize=20', (j) {
      final m = nesneOku(j);
      if (m.containsKey('posts')) {
        if (m['page'] != sayfa) throw const FormatException();
        return Sayfa.fromJson({
          'items': m['posts'],
          'hasNext': m['more'],
        }, (p) => Post.web(p, bakan));
      }
      return Sayfa.fromJson(m, _gonderi);
    });
  }

  Future<Post> gonderi(int id, int bakan) => _oku('$gonderiler/$id', (j) {
    final m = nesneOku(j);
    if (m.containsKey('post')) {
      return Post.web(nesneOku(m['post']), bakan, parcalar: m['pieces']);
    }
    return _gonderi(m);
  });
  Future<void> paylas(int kombinId, String metin) async {
    await api.postJson(gonderiler, {'outfitId': kombinId, 'text': metin});
  }

  Future<void> duzenle(int id, String metin) async {
    await api.putJson('$gonderiler/$id', {'caption': metin});
  }

  Future<void> sil(int id) => api.deleteIstegi('$gonderiler/$id');
  Future<void> begeni(int id, bool ekle) async {
    final yol = '$gonderiler/$id/like';
    if (ekle) {
      await api.putJson(yol, {});
    } else {
      await api.deleteIstegi(yol);
    }
  }

  Future<Sayfa<Comment>> yorumlar(int id, int sayfa, {bool eski = false}) {
    if (eski) {
      return _sayfa('$gonderiler/$id/comments', sayfa, Comment.fromJson);
    }
    if (sayfa < 1) throw const ApiException(ApiHataTuru.dogrulama);
    return _oku('$gonderiler/$id?page=$sayfa', (j) {
      final m = nesneOku(j);
      if (nesneOku(m['post'])['id'] != id || m['commentPage'] != sayfa) {
        throw const FormatException();
      }
      return Sayfa.fromJson(
        {'items': m['comments'], 'hasNext': m['moreComments']},
        (y) =>
            Comment.fromJson({...y, 'postId': id, 'displayName': y['author']}),
      );
    });
  }

  Future<void> yorumYaz(int id, String metin) async {
    await api.postJson('$gonderiler/$id/comments', {'text': metin});
  }

  Future<void> yorumSil(int id, int yorumId) =>
      api.deleteIstegi('$gonderiler/$id/comments/$yorumId');
}

void kuraliDenetle(String? hata) {
  if (hata != null) {
    throw ApiException(
      ApiHataTuru.dogrulama,
      alanHatalari: {
        'form': [hata],
      },
    );
  }
}

void yetkiDenetle(bool izin) {
  if (!izin) throw const ApiException(ApiHataTuru.yasak);
}
