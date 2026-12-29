import '../logic/form_dogrulama.dart';
import '../models/hesap_bilgisi.dart';
import '../models/outfit.dart';
import '../models/post.dart';
import 'api_exception.dart';
import 'paylasim_servisi.dart';

class SosyalRepository {
  SosyalRepository(this.servis, this.hesap);
  final PaylasimServisi servis;
  final HesapBilgisi hesap;

  bool sahibiMi(Post p) => p.userId == hesap.id;
  bool silebilir(int yazar) => yazar == hesap.id || hesap.yoneticiMi;

  Future<Sayfa<Post>> akis(int sayfa, {bool moderasyon = false}) async {
    yetkiDenetle(!moderasyon || hesap.yoneticiMi);
    final sonuc = await servis.akis(sayfa, moderasyon, hesap.id);
    for (final p in sonuc.kayitlar) {
      _kontrol(p);
    }
    return sonuc;
  }

  void _kontrol(Post p) {
    if (p.myLike != null && p.myLike!.userId != hesap.id) {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    }
  }

  Future<Post> getir(int id) async {
    final p = await servis.gonderi(id, hesap.id);
    if (p.id != id) throw const ApiException(ApiHataTuru.gecersizVeri);
    _kontrol(p);
    return p;
  }

  Future<void> paylas(Outfit k, String metin) async {
    yetkiDenetle(k.userId == hesap.id);
    kuraliDenetle(gonderiDogrula(metin));
    await servis.paylas(k.id, metin.trim());
  }

  Future<void> duzenle(Post p, String metin) async {
    yetkiDenetle(sahibiMi(p));
    kuraliDenetle(aciklamaDogrula(metin));
    await servis.duzenle(p.id, metin.trim());
  }

  Future<void> sil(Post p) async {
    yetkiDenetle(silebilir(p.userId));
    await servis.sil(p.id);
  }

  Future<void> begeniyiDegistir(Post p) =>
      servis.begeni(p.id, p.myLike == null);

  Future<Sayfa<Comment>> yorumlar(
    int id,
    int sayfa, {
    bool eski = false,
  }) async {
    final sonuc = await servis.yorumlar(id, sayfa, eski: eski);
    if (sonuc.kayitlar.any((y) => y.postId != id)) {
      throw const ApiException(ApiHataTuru.gecersizVeri);
    }
    return sonuc;
  }

  Future<void> yorumYaz(int id, String metin) async {
    kuraliDenetle(yorumDogrula(metin));
    await servis.yorumYaz(id, metin.trim());
  }

  Future<void> yorumSil(Comment yorum) async {
    yetkiDenetle(silebilir(yorum.userId));
    await servis.yorumSil(yorum.postId, yorum.id);
  }
}
