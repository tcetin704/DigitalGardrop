import 'dart:typed_data';

import '../models/clothing_item.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'fotograf_secici.dart';

typedef Json = Map<String, dynamic>;

class Secim {
  const Secim(
    this.id,
    this.ad,
    this.kombin,
    this.uygun,
    this.parcalar, {
    this.uygunsuzluk,
  });
  final int id;
  final String ad;
  final bool kombin;
  final bool uygun;
  final String? uygunsuzluk;
  final List<ClothingItem> parcalar;
  String get anahtar => '${kombin ? "o" : "c"}$id';
}

class Deneme {
  Deneme(Json j)
    : id = j['id'] as String,
      ad = j['title'] as String,
      durum = j['status'] as String,
      hata = j['error'] as String?,
      secim = j['outfitId'] == null
          ? 'c${j["clothingItemId"]}'
          : 'o${j["outfitId"]}',
      zaman = DateTime.parse(j['createdAt'] as String).toLocal() {
    if (!RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(id) ||
        !['Pending', 'Processing', 'Succeeded', 'Failed'].contains(durum)) {
      throw const FormatException('Geçersiz deneme');
    }
  }
  final String id, ad, durum, secim;
  final DateTime zaman;
  final String? hata;
  bool get bekliyor => durum == 'Pending' || durum == 'Processing';
}

typedef Katalog = ({bool bagli, List<Secim> giysiler, List<Secim> kombinler});
typedef Oneri = ({
  String metin,
  String kaynak,
  List<ClothingItem> parcalar,
  String niyet,
  String bilgi,
});

class StudyoServisi {
  StudyoServisi(this._api);
  final ApiClient _api;

  T _oku<T>(T Function() cozum) {
    try {
      return cozum();
    } on FormatException {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    } on TypeError {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    }
  }

  List<ClothingItem> _parcalar(Object? veri) => (veri as List).map((v) {
    final p = ClothingItem.fromJson(v as Json);
    return p.copyWith(imageUrl: _api.gorselAdresiniCoz(p.imageUrl));
  }).toList();

  Secim _secim(Json j, bool kombin) => Secim(
    j['id'] as int,
    j['name'] as String,
    kombin,
    j['available'] as bool? ?? false,
    _parcalar(j['items']),
    uygunsuzluk: j['unavailableReason'] as String?,
  );

  Future<Katalog> katalog() async {
    final cevap = await _api.getJson('/api/tryon/catalog');
    return _oku(() {
      final j = cevap as Json;
      return (
        bagli: j['configured'] as bool,
        giysiler: (j['clothes'] as List)
            .map((o) => _secim(o as Json, false))
            .toList(),
        kombinler: (j['outfits'] as List)
            .map((o) => _secim(o as Json, true))
            .toList(),
      );
    });
  }

  Future<List<Secim>> kombinler() async {
    final j = await _api.getJson('/api/outfits');
    return _oku(() => (j as List).map((o) => _secim(o as Json, true)).toList());
  }

  Future<Secim> kaydet(String ad, List<int> ids) async {
    final j = await _api.postJson('/api/outfits', {
      'name': ad.trim(),
      'itemIds': ids,
    });
    return _oku(() => _secim(j as Json, true));
  }

  Future<List<Deneme>> denemeler() async {
    final j = await _api.getJson('/api/tryon');
    return _oku(() => (j as List).map((v) => Deneme(v as Json)).toList());
  }

  Future<Deneme> baslat(
    Secim s,
    SecilenFotograf foto, {
    required bool onay,
  }) async {
    if (!onay ||
        !s.uygun ||
        foto.baytlar.isEmpty ||
        foto.baytlar.length > 5242880) {
      throw const ApiException(ApiHataTuru.dogrulama);
    }
    final j = await _api.postDosya(
      '/api/tryon',
      alanAdi: 'photo',
      dosyaAdi: 'photo',
      baytlar: foto.baytlar,
      alanlar: {
        'consent': 'true',
        s.kombin ? 'outfitId' : 'clothingItemId': s.id.toString(),
      },
    );
    return _oku(() => Deneme(j as Json));
  }

  Future<Uint8List> gorsel(Deneme d) => _api.denemeGorseli(d.id);
  Future<void> sil(Deneme d) => _api.deleteIstegi('/api/tryon/${d.id}');

  Future<Oneri> sor(
    String mesaj,
    List<Json> gecmis, {
    required bool izin,
  }) async {
    final cevap = await _api.postJson('/api/styleassistant/chat', {
      'message': mesaj,
      'history': gecmis,
      'allowExternalAi': izin,
    });
    return _oku(() {
      final j = cevap as Json;
      final hava = j['weather'] as Json?;
      final bilgi = [
        if (hava != null) '${hava["location"]} · ${hava["temperatureC"]} °C',
        ...(j['warnings'] as List).cast<String>(),
      ];
      return (
        metin: j['message'] as String,
        kaynak: j['source'] as String,
        parcalar: _parcalar(j['items']),
        niyet: j['intent'] as String,
        bilgi: bilgi.join('\n'),
      );
    });
  }
}
