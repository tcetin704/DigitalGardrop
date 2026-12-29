import 'package:flutter/material.dart';

import '../services/api_exception.dart';

Future<bool> iosGecisi(BuildContext context, Future<void> Function() ac) async {
  try {
    await ac();
    return true;
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            e is ApiException
                ? e.kullaniciMesaji
                : 'Ekran açılamadı. Bağlantını kontrol edip tekrar dene.',
          ),
        ),
      );
    }
    return false;
  }
}
