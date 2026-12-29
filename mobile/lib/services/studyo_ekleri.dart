part of 'studyo_servisi.dart';

class YuzAlani {
  const YuzAlani(this.x, this.y, this.en, this.boy);
  final int x, y, en, boy;
  bool get gecerli =>
      x >= 0 &&
      y >= 0 &&
      en >= 200 &&
      en <= 8000 &&
      boy >= 200 &&
      boy <= 6500 &&
      x + en <= 10000 &&
      y + boy <= 10000;
  factory YuzAlani.oku(Json j) {
    final a = YuzAlani(
      j['x'] as int,
      j['y'] as int,
      j['width'] as int,
      j['height'] as int,
    );
    if (!a.gecerli) throw const FormatException();
    return a;
  }
  Map<String, String> get alanlar => {
    'faceX': '$x',
    'faceY': '$y',
    'faceWidth': '$en',
    'faceHeight': '$boy',
  };
}

typedef Konusma = ({String id, String ad, DateTime tarih});
typedef Mesaj = ({String soru, Oneri yanit});

extension StudyoEkleri on StudyoServisi {
  static const _yol = '/api/styleassistant/conversations';
  Future<Uint8List> onFotograf() => _api.profilOnYuz();
  Future<void> webAc(String yol) => _api.iosEkrani(yol);
  String _id(String id) {
    if (!RegExp(r'^[a-fA-F0-9]{8}-(?:[a-fA-F0-9]{4}-){3}[a-fA-F0-9]{12}$')
        .hasMatch(id)) {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    }
    return id;
  }

  Konusma _ozet(Json j) => (
    id: _id(j['id'] as String),
    ad: j['title'] as String,
    tarih: DateTime.parse(j['updatedAt'] as String).toLocal(),
  );
  Future<List<Konusma>> arsiv() async {
    final j = await _api.getJson(_yol);
    return _oku(() => (j as List).map((e) => _ozet(e as Json)).toList());
  }

  Future<List<Mesaj>> sohbetAc(String id) async {
    final j = await _api.getJson('$_yol/${_id(id)}');
    return _oku(() {
      final veri = j as Json;
      if (veri['id'] != id) throw const FormatException();
      return (veri['exchanges'] as List)
          .cast<Json>()
          .map(
            (e) => (
              soru: e['message'] as String,
              yanit: _oneri(e['answer'] as Json),
            ),
          )
          .toList();
    });
  }

  Future<({Konusma sohbet, Oneri yanit})> mesajYaz(
    String? id,
    String metin, {
    required bool izin,
  }) async {
    if (metin.trim().isEmpty || metin.length > 1000) {
      throw const ApiException(ApiHataTuru.dogrulama);
    }
    final j = await _api.postJson(
      id == null ? _yol : '$_yol/${_id(id)}/messages',
      {'message': metin.trim(), 'allowExternalAi': izin},
    );
    return _oku(() {
      final veri = j as Json;
      final sohbet = _ozet(veri['conversation'] as Json);
      if (id != null && id != sohbet.id) throw const FormatException();
      return (sohbet: sohbet, yanit: _oneri(veri['answer'] as Json));
    });
  }

  Future<Konusma> adlandir(String id, String ad) async {
    if (ad.trim().isEmpty || ad.trim().length > 80) {
      throw const ApiException(ApiHataTuru.dogrulama);
    }
    final j = await _api.putJson('$_yol/${_id(id)}', {'title': ad.trim()});
    return _oku(() => _ozet(j as Json));
  }

  Future<void> sohbetSil(String id) => _api.deleteIstegi('$_yol/${_id(id)}');
}
