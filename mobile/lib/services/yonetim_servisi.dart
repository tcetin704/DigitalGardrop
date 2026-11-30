import '../models/category.dart';
import 'api_client.dart';
import 'api_exception.dart';

/// 6. HAFTA: Yönetici işlemleri (`/api/categories`).
///
/// Ekleme, düzenleme ve silme backend'de yalnızca Admin rolüne açıktır.
/// Sıradan bir kullanıcı bu istekleri yaparsa sunucu 403 döner; mobilde
/// menünün gizlenmesi tek başına güvenlik sayılmaz.
class YonetimServisi {
  YonetimServisi(this._api);

  static const String _yol = '/api/categories';

  final ApiClient _api;

  Future<List<Category>> kategorileriGetir() async {
    final json = await _api.getJson(_yol);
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

  Future<Category> kategoriEkle(String ad) async {
    final json = await _api.postJson(_yol, {'name': ad.trim()});
    if (json is! Map<String, dynamic>) {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    }
    try {
      return Category.fromJson(json);
    } on FormatException catch (hata) {
      throw ApiException(ApiHataTuru.gecersizVeri, ayrinti: hata.message);
    }
  }

  Future<void> kategoriGuncelle(int id, String ad) async {
    await _api.putJson('$_yol/$id', {'name': ad.trim()});
  }

  /// Kıyafeti olan kategori silinemez; sunucu 409 döner.
  Future<void> kategoriSil(int id) => _api.deleteIstegi('$_yol/$id');
}
