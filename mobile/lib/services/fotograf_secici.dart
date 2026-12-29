import 'dart:typed_data';

import 'package:image_picker/image_picker.dart';

/// 6. HAFTA: Galeriden seçilen fotoğraf.
class SecilenFotograf {
  const SecilenFotograf({required this.baytlar, required this.ad});

  final Uint8List baytlar;
  final String ad;
}

/// Fotoğraf seçme işlemi. Testlerde sahte bir fonksiyon verilebilir.
typedef FotografSecici = Future<SecilenFotograf?> Function();

/// image_picker ile galeriden fotoğraf seçer; vazgeçilirse null döner.
///
/// Boyut sınırlaması ve sıkıştırma sayesinde dosya genellikle web'in 5 MB
/// sınırının altında kalır; iOS'taki HEIC fotoğraflar JPEG'e çevrilir.
Future<SecilenFotograf?> galeridenFotografSec() async {
  final dosya = await ImagePicker().pickImage(
    source: ImageSource.gallery,
    maxWidth: 1600,
    maxHeight: 1600,
    imageQuality: 85,
    requestFullMetadata: false,
  );
  if (dosya == null) {
    return null;
  }
  return SecilenFotograf(baytlar: await dosya.readAsBytes(), ad: dosya.name);
}
