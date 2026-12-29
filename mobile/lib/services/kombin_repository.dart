import '../logic/form_dogrulama.dart';
import '../models/clothing_item.dart';
import '../models/outfit.dart';
import 'api_exception.dart';
import 'kiyafet_repository.dart';
import 'paylasim_servisi.dart';

/// Oturumluk taslaklar sunucu kayıtlarıyla karışmaz ve paylaşılamaz.
class KombinRepository {
  KombinRepository(this.gardirop, this.kullaniciId, this.servis);
  final KiyafetRepository gardirop;
  final int kullaniciId;
  final PaylasimServisi? servis;
  bool get yerel => servis == null;

  final _taslaklar = <int, Outfit>{};
  int _siradakiId = 1;

  Future<List<ClothingItem>> secenekler() async {
    final liste = await gardirop.kiyafetleriGetir();
    return liste.where(_benim).toList();
  }

  bool _benim(ClothingItem k) =>
      k.userId == kullaniciId ||
      (k.userId == null && gardirop is OrnekVeriRepository);

  Future<List<Outfit>> listele() async {
    final api = servis;
    if (api == null) return _taslaklar.values.toList();
    final liste = await api.kombinListesi(kullaniciId);
    return liste.where((k) => k.userId == kullaniciId).toList();
  }

  Future<Outfit> getir(int id) async {
    final api = servis;
    final k = api == null ? _taslaklar[id] : await api.kombin(id, kullaniciId);
    if (k == null) throw const ApiException(ApiHataTuru.bulunamadi);
    yetkiDenetle(k.userId == kullaniciId && id == k.id);
    return k;
  }

  Future<void> kaydet({
    Outfit? mevcut,
    required String ad,
    required String aciklama,
    required List<ClothingItem> parcalar,
  }) async {
    yetkiDenetle(
      (mevcut == null || mevcut.userId == kullaniciId) &&
          parcalar.every(_benim),
    );
    kuraliDenetle(
      kombinAdiDogrula(ad) ??
          aciklamaDogrula(aciklama) ??
          parcalariDogrula(parcalar.map((k) => k.id)),
    );
    final api = servis;
    if (api != null) {
      await api.kombinKaydet(mevcut?.id, {
        'name': ad.trim(),
        'description': aciklama.trim(),
        'itemIds': parcalar.map((k) => k.id).toList(),
      });
      return;
    }
    final id = mevcut?.id ?? _siradakiId++;
    _taslaklar[id] = Outfit(
      id: id,
      userId: kullaniciId,
      name: ad.trim(),
      description: aciklama.trim(),
      items: parcalar.map(OutfitItem.new).toList(),
    );
  }

  Future<void> sil(Outfit k) async {
    yetkiDenetle(k.userId == kullaniciId);
    if (yerel) {
      _taslaklar.remove(k.id);
    } else {
      await servis!.kombinSil(k.id);
    }
  }
}
