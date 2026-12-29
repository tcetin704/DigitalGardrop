import 'dart:typed_data';

import '../models/clothing_item.dart';
import 'api_client.dart';
import 'api_exception.dart';
import 'fotograf_secici.dart';

part 'studyo_ekleri.dart';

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

typedef Katalog = ({
  bool bagli,
  bool profilli,
  List<Secim> giysiler,
  List<Secim> kombinler,
});
typedef Oneri = ({
  String metin,
  String kaynak,
  List<ClothingItem> parcalar,
  String niyet,
  String bilgi,
});

class DenemeProfili {
  const DenemeProfili(this.degerler, this.portre, [this.alan]);
  final YuzAlani? alan;
  final Map<String, int> degerler;
  final bool portre;
}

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

  List<Secim> _secimler(Object? ham, bool kombin) {
    final anahtarlar = <int>{};
    return (ham as List).map((e) {
      final secim = _secim(e as Json, kombin);
      if (secim.id <= 0 ||
          !anahtarlar.add(secim.id) ||
          (!kombin &&
              (secim.parcalar.length != 1 ||
                  secim.parcalar.single.id != secim.id))) {
        throw const FormatException('Geçersiz katalog');
      }
      return secim;
    }).toList();
  }

  Future<Katalog> katalog() async {
    final cevap = await _api.getJson('/api/tryon/catalog');
    return _oku(() {
      final j = cevap as Json;
      return (
        bagli: j['configured'] as bool,
        profilli: j['hasProfile'] as bool? ?? false,
        giysiler: _secimler(j['clothes'], false),
        kombinler: _secimler(j['outfits'], true),
      );
    });
  }

  Future<List<Secim>> kombinler() async {
    final j = await _api.getJson('/api/outfits');
    return _oku(() => (j as List).map((o) => _secim(o as Json, true)).toList());
  }

  Future<Secim> kaydet(String ad, List<int> ids) async {
    if (ad.trim().length < 3 ||
        ad.trim().length > 80 ||
        ids.length < 2 ||
        ids.length > 30 ||
        ids.toSet().length != ids.length ||
        ids.any((id) => id <= 0)) {
      throw const ApiException(ApiHataTuru.dogrulama);
    }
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
    SecilenFotograf? foto, {
    bool profil = false,
    required bool onay,
  }) async {
    if (!onay ||
        !s.uygun ||
        s.id <= 0 ||
        (s.kombin
            ? s.parcalar.length < 2 || s.parcalar.length > 10
            : s.parcalar.length != 1) ||
        profil == (foto != null) ||
        (foto != null && !_gecerli(foto))) {
      throw const ApiException(ApiHataTuru.dogrulama);
    }
    final j = await _api.formGonder(
      '/api/tryon',
      {
        if (profil) 'useSavedProfile': 'true',
        'consent': 'true',
        s.kombin ? 'outfitId' : 'clothingItemId': s.id.toString(),
      },
      dosyalar: {if (foto != null) 'photo': foto.baytlar},
    );
    return _oku(() => Deneme(j as Json));
  }

  static const profilYolu = '/api/tryon/profile';
  static const olculer = {
    'heightCm': ('Boy', 120, 230),
    'chestCm': ('Göğüs', 50, 180),
    'waistCm': ('Bel', 40, 180),
    'hipCm': ('Kalça', 50, 200),
  };
  static const acilar = {
    'front': 'Önden',
    'side': 'Yandan',
    'back': 'Arkadan',
    'face': 'Portre',
  };
  bool _gecerli(SecilenFotograf f) =>
      f.baytlar.isNotEmpty && f.baytlar.length <= 5242880;
  static bool uygunOlcu(String k, int? n) {
    final aralik = olculer[k]!;
    return n != null && n >= aralik.$2 && n <= aralik.$3;
  }

  Future<DenemeProfili?> profilGetir() async {
    final j = await _api.getJson(profilYolu);
    return _oku(() {
      final veri = j as Json;
      if (!(veri['configured'] as bool)) return null;
      final degerler = {for (final k in olculer.keys) k: veri[k] as int};
      if (degerler.entries.any((e) => !uygunOlcu(e.key, e.value))) {
        throw const FormatException();
      }
      return DenemeProfili(
        degerler,
        veri['hasFace'] as bool? ?? false,
        veri['faceArea'] == null
            ? null
            : YuzAlani.oku(veri['faceArea'] as Json),
      );
    });
  }

  Future<void> profilKaydet(
    Map<String, int> degerler,
    Map<String, SecilenFotograf> resimler, {
    required bool onay,
    required bool mevcut,
    bool alanGuncelle = false,
    YuzAlani? alan,
  }) async {
    if (alan != null && !alan.gecerli) {
      throw const ApiException(ApiHataTuru.dogrulama);
    }
    final sayi = ['front', 'side', 'back'].where(resimler.containsKey).length;
    if (!onay ||
        (sayi != 3 && (!mevcut || sayi != 0)) ||
        olculer.keys.any((k) => !uygunOlcu(k, degerler[k])) ||
        resimler.entries.any(
          (e) => !acilar.containsKey(e.key) || !_gecerli(e.value),
        )) {
      throw const ApiException(ApiHataTuru.dogrulama);
    }
    final cevap = await _api.formGonder(
      profilYolu,
      {
        'consent': 'true',
        if (alanGuncelle) 'updateFaceArea': 'true',
        if (alanGuncelle && alan != null) ...alan.alanlar,
        for (final k in olculer.keys) k: degerler[k].toString(),
      },
      dosyalar: {for (final e in resimler.entries) e.key: e.value.baytlar},
    );
    if (cevap is! Json || cevap['configured'] != true) {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    }
  }

  Future<void> profilSil() => _api.deleteIstegi(profilYolu);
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
    return _oku(() => _oneri(cevap as Json));
  }

  Oneri _oneri(Json j) {
    final hava = j['weather'] as Json?;
    final bilgi = [
      if (hava != null) '${hava["location"]} · ${hava["temperatureC"]} °C',
      ...(j['warnings'] as List).cast<String>(),
      for (final k in (j['savedOutfits'] as List? ?? []).cast<Json>())
        'Kombin · ${k["name"]}',
      for (final c in (j['citations'] as List? ?? []).cast<Json>())
        if (Uri.tryParse(c['url'] as String)?.scheme == 'https')
          '${c["title"]} — ${c["url"]}',
    ];
    return (
      metin: j['message'] as String,
      kaynak: j['source'] as String,
      parcalar: _parcalar(j['items']),
      niyet: j['intent'] as String,
      bilgi: bilgi.join('\n'),
    );
  }
}
