import '../data/ornek_kiyafetler.dart';
import '../data/secenekler.dart';
import '../models/category.dart';
import '../models/clothing_item.dart';
import '../models/kiyafet_form_verisi.dart';
import 'api_client.dart';
import 'studyo_servisi.dart';
import 'api_exception.dart';

/// 4. HAFTA: Ekranların veri kaynağı.
///
/// Ekranlar verinin API'den mi yoksa yerel listeden mi geldiğini bilmez;
/// yalnızca bu arayüzü kullanır. Böylece testlerde sahte kaynak verilebilir.
abstract class KiyafetRepository {
  /// Ekranda "veri kaynağı" etiketi olarak gösterilir.
  String get kaynakAdi;

  Future<List<ClothingItem>> kiyafetleriGetir();

  // 5. HAFTA: CRUD. Varsayılan olarak salt okunur; yazma destekleyen
  // kaynaklar bu metotları ezer ve [yazilabilir] değerini true yapar.

  /// Ekleme/düzenleme/silme destekleniyor mu?
  bool get yazilabilir => false;

  Future<ClothingItem> kiyafetGetir(int id) =>
      throw UnsupportedError('$kaynakAdi kıyafet detayı desteklemiyor.');

  Future<ClothingItem> kiyafetEkle(KiyafetFormVerisi veri) =>
      throw UnsupportedError('$kaynakAdi ekleme desteklemiyor.');

  Future<void> kiyafetGuncelle(int id, KiyafetFormVerisi veri) =>
      throw UnsupportedError('$kaynakAdi düzenleme desteklemiyor.');

  Future<void> kiyafetSil(int id) =>
      throw UnsupportedError('$kaynakAdi silme desteklemiyor.');

  /// 6. HAFTA: Fotoğraf yükleme destekleniyor mu?
  bool get fotografYuklenebilir => false;

  /// 6. HAFTA: Kıyafete fotoğraf yükler; güncel kaydı döndürür.
  Future<ClothingItem> fotografYukle(
    int id,
    List<int> baytlar,
    String dosyaAdi,
  ) => throw UnsupportedError('$kaynakAdi fotoğraf yüklemeyi desteklemiyor.');

  /// Form için kategori listesi.
  Future<List<Category>> kategorileriGetir() async => varsayilanKategoriler;

  /// Kaynak bağlantı açıyorsa kapatır. Varsayılan: hiçbir şey yapmaz.
  void kapat() {}
}

/// Gerçek ASP.NET Core Web API'den veri çeken kaynak.
class ApiKiyafetRepository extends KiyafetRepository {
  ApiKiyafetRepository([ApiClient? api]) : _api = api ?? ApiClient();

  static const String _yol = '/api/clothingitems';

  final ApiClient _api;
  late final StudyoServisi studyo = StudyoServisi(_api);

  @override
  String get kaynakAdi => 'Web API';

  @override
  bool get yazilabilir => true;

  @override
  Future<List<ClothingItem>> kiyafetleriGetir() async {
    final json = await _api.getJson(_yol);
    try {
      return kiyafetListesiniCoz(json).map(_gorseliCoz).toList();
    } on FormatException catch (hata) {
      throw ApiException(ApiHataTuru.gecersizVeri, ayrinti: hata.message);
    }
  }

  /// 5. HAFTA: GET /api/clothingitems/{id}
  @override
  Future<ClothingItem> kiyafetGetir(int id) async {
    return _tekKiyafetCoz(await _api.getJson('$_yol/$id'));
  }

  /// 5. HAFTA: POST /api/clothingitems -> 201 + oluşturulan kayıt
  @override
  Future<ClothingItem> kiyafetEkle(KiyafetFormVerisi veri) async {
    return _tekKiyafetCoz(await _api.postJson(_yol, _sunucuyaUygun(veri)));
  }

  /// 5. HAFTA: PUT /api/clothingitems/{id} -> 204
  @override
  Future<void> kiyafetGuncelle(int id, KiyafetFormVerisi veri) async {
    await _api.putJson('$_yol/$id', _sunucuyaUygun(veri));
  }

  /// 5. HAFTA: DELETE /api/clothingitems/{id} -> 204
  @override
  Future<void> kiyafetSil(int id) => _api.deleteIstegi('$_yol/$id');

  @override
  bool get fotografYuklenebilir => true;

  /// 6. HAFTA: POST /api/clothingitems/{id}/image (multipart, alan: file)
  @override
  Future<ClothingItem> fotografYukle(
    int id,
    List<int> baytlar,
    String dosyaAdi,
  ) async {
    return _tekKiyafetCoz(
      await _api.postDosya(
        '$_yol/$id/image',
        alanAdi: 'file',
        baytlar: baytlar,
        dosyaAdi: dosyaAdi,
      ),
    );
  }

  /// 6. HAFTA: Backend'e eklenen /api/categories listesi kullanılır. Backend
  /// eski sürümdeyse (404) tohum verisindeki kategorilere döner.
  @override
  Future<List<Category>> kategorileriGetir() async {
    final Object? json;
    try {
      json = await _api.getJson('/api/categories');
    } on ApiException catch (hata) {
      // Kategori API'si olmayan eski bir backend: tohum verisindeki liste.
      if (hata.tur == ApiHataTuru.bulunamadi) {
        return varsayilanKategoriler;
      }
      rethrow;
    }
    // 6. HAFTA: Sunucunun listesi esas alinir. Bos liste "henuz kategori
    // yok" demektir; sabit kategorilere donulmez (sunucuda olmayan bir
    // kategoriyle kayit 400 alirdi).
    if (json is! List) {
      throw const ApiException(
        ApiHataTuru.gecersizVeri,
        ayrinti: 'Kategori listesi bekleniyordu.',
      );
    }
    try {
      return json
          .whereType<Map<String, dynamic>>()
          .map(Category.fromJson)
          .toList();
    } on FormatException catch (hata) {
      throw ApiException(ApiHataTuru.gecersizVeri, ayrinti: hata.message);
    }
  }

  @override
  void kapat() => _api.kapat();

  // Sunucu gorsel adresini "/uploads/..." gibi goreli verir;
  // Image.network icin tam adrese cevrilir.
  ClothingItem _gorseliCoz(ClothingItem kiyafet) =>
      kiyafet.copyWith(imageUrl: _api.gorselAdresiniCoz(kiyafet.imageUrl));

  // Duzenlemede gorsel adresi sunucunun sakladigi goreli bicime geri cevrilir.
  Map<String, dynamic> _sunucuyaUygun(KiyafetFormVerisi veri) =>
      veri.copyWith(imageUrl: _api.goreliGorselAdresi(veri.imageUrl)).toJson();

  ClothingItem _tekKiyafetCoz(Object? json) {
    if (json is! Map<String, dynamic>) {
      throw const ApiException(
        ApiHataTuru.gecersizVeri,
        ayrinti: 'Kıyafet nesnesi bekleniyordu.',
      );
    }
    try {
      return _gorseliCoz(ClothingItem.fromJson(json));
    } on FormatException catch (hata) {
      throw ApiException(ApiHataTuru.gecersizVeri, ayrinti: hata.message);
    }
  }
}

/// API hazır değilken veya testlerde kullanılan yerel örnek veri kaynağı.
/// 5. HAFTA: Ekleme/düzenleme/silme bellekte yapılır (uygulama kapanınca
/// sıfırlanır).
class OrnekVeriRepository extends KiyafetRepository {
  OrnekVeriRepository({List<ClothingItem> kiyafetler = ornekKiyafetler})
    : _kiyafetler = [...kiyafetler];

  final List<ClothingItem> _kiyafetler;

  @override
  String get kaynakAdi => 'Yerel örnek veri';

  @override
  bool get yazilabilir => true;

  @override
  Future<List<ClothingItem>> kiyafetleriGetir() async =>
      List.unmodifiable(_kiyafetler);

  @override
  Future<ClothingItem> kiyafetGetir(int id) async =>
      _kiyafetler[_indeksBul(id)];

  @override
  Future<ClothingItem> kiyafetEkle(KiyafetFormVerisi veri) async {
    final yeniId =
        _kiyafetler.fold<int>(0, (enBuyuk, k) {
          return k.id > enBuyuk ? k.id : enBuyuk;
        }) +
        1;
    final kiyafet = _olustur(yeniId, veri);
    _kiyafetler.add(kiyafet);
    return kiyafet;
  }

  @override
  Future<void> kiyafetGuncelle(int id, KiyafetFormVerisi veri) async {
    _kiyafetler[_indeksBul(id)] = _olustur(id, veri);
  }

  @override
  Future<void> kiyafetSil(int id) async {
    _kiyafetler.removeAt(_indeksBul(id));
  }

  int _indeksBul(int id) {
    final indeks = _kiyafetler.indexWhere((k) => k.id == id);
    if (indeks < 0) {
      throw const ApiException(ApiHataTuru.bulunamadi, durumKodu: 404);
    }
    return indeks;
  }

  ClothingItem _olustur(int id, KiyafetFormVerisi veri) {
    final kategori = varsayilanKategoriler.firstWhere(
      (k) => k.id == veri.categoryId,
      orElse: () => throw const ApiException(
        ApiHataTuru.dogrulama,
        durumKodu: 400,
        alanHatalari: {
          'CategoryId': ['Geçerli bir kategori seçiniz.'],
        },
      ),
    );
    return ClothingItem(
      id: id,
      name: veri.name.trim(),
      category: kategori.name,
      categoryId: kategori.id,
      color: veri.color.trim(),
      season: veri.season,
      style: veri.style,
      imageUrl: veri.imageUrl,
    );
  }
}
