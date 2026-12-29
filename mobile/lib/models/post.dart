import 'json_yardimcilari.dart';
import 'outfit.dart';

class Like {
  const Like({required this.postId, required this.userId});
  final int postId, userId;
  factory Like.fromJson(JsonNesnesi json) => Like(
    postId: kimlikOku(json, 'postId'),
    userId: kimlikOku(json, 'userId'),
  );
  JsonNesnesi toJson() => {'postId': postId, 'userId': userId};
}

class Comment {
  const Comment({
    required this.id,
    required this.postId,
    required this.userId,
    required this.displayName,
    required this.text,
  });
  final int id, postId, userId;
  final String displayName, text;
  factory Comment.fromJson(JsonNesnesi json) => Comment(
    id: kimlikOku(json, 'id'),
    postId: kimlikOku(json, 'postId'),
    userId: kimlikOku(json, 'userId'),
    displayName: zorunluString(json, 'displayName'),
    text: zorunluString(json, 'text'),
  );
  JsonNesnesi toJson() => {
    'id': id,
    'postId': postId,
    'userId': userId,
    'displayName': displayName,
    'text': text,
  };
}

class Post {
  const Post({
    required this.id,
    required this.userId,
    required this.displayName,
    required this.outfit,
    this.kombinAdi,
    this.parcalar = const [],
    required this.caption,
    required this.likeCount,
    required this.commentCount,
    this.myLike,
  });
  final int id, userId, likeCount, commentCount;
  final String displayName, caption;
  final Outfit? outfit;
  final String? kombinAdi;
  final List<({int id, String ad, bool fotograf})> parcalar;
  factory Post.web(JsonNesnesi j, int bakan, {Object? parcalar}) {
    final id = kimlikOku(j, 'id');
    final sayi = zorunluInt(j, 'likeCount'),
        yorum = zorunluInt(j, 'commentCount');
    if (sayi < 0 || yorum < 0 || j['liked'] is! bool) {
      throw const FormatException();
    }
    return Post(
      id: id,
      userId: kimlikOku(j, 'userId'),
      displayName: zorunluString(j, 'author'),
      outfit: null,
      kombinAdi: zorunluString(j, 'outfitName'),
      caption: zorunluString(j, 'text'),
      likeCount: sayi,
      commentCount: yorum,
      myLike: j['liked'] == true ? Like(postId: id, userId: bakan) : null,
      parcalar: listeOku(
        parcalar ?? [],
        (p) => (
          id: kimlikOku(p, 'id'),
          ad: zorunluString(p, 'name'),
          fotograf: p['hasPhoto'] == true,
        ),
      ),
    );
  }
  final Like? myLike;
  factory Post.fromJson(
    JsonNesnesi json, {
    Outfit Function(JsonNesnesi) kombinCoz = Outfit.fromJson,
  }) {
    final post = Post(
      id: kimlikOku(json, 'id'),
      userId: kimlikOku(json, 'userId'),
      displayName: zorunluString(json, 'displayName'),
      outfit: kombinCoz(nesneOku(json['outfit'])),
      caption: istegeBagliString(json, 'caption') ?? '',
      likeCount: zorunluInt(json, 'likeCount'),
      commentCount: zorunluInt(json, 'commentCount'),
      myLike: json['myLike'] == null
          ? null
          : Like.fromJson(nesneOku(json['myLike'])),
    );
    if (post.userId != post.outfit?.userId ||
        post.likeCount < 0 ||
        post.commentCount < 0 ||
        (post.myLike != null && post.myLike!.postId != post.id)) {
      throw const FormatException('Tutarsız gönderi bilgisi.');
    }
    return post;
  }
  JsonNesnesi toJson() => {
    'id': id,
    'userId': userId,
    'displayName': displayName,
    if (outfit != null)
      'outfit': outfit!.toJson()
    else ...{
      'outfitName': kombinAdi,
      'author': displayName,
      'text': caption,
      'liked': myLike != null,
    },
    'caption': caption,
    'likeCount': likeCount,
    'commentCount': commentCount,
    'myLike': myLike?.toJson(),
  };
}

class Sayfa<T> {
  const Sayfa(this.kayitlar, this.devamiVar);
  final List<T> kayitlar;
  final bool devamiVar;
  factory Sayfa.fromJson(JsonNesnesi json, T Function(JsonNesnesi) cevir) {
    final liste = listeOku(json['items'], cevir);
    final devam = json['hasNext'];
    if (devam is! bool || (devam && liste.isEmpty)) {
      throw const FormatException('Geçersiz sayfa bilgisi.');
    }
    return Sayfa(liste, devam);
  }
}
