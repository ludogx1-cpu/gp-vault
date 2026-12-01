import 'package:flutter/foundation.dart';

class ApiConstants {
  // Use localhost when debugging, or your Render URL in production
  static const String baseUrl = kDebugMode
      ? 'https://golden-paw-vault.onrender.com' // You can change this to 'http://localhost:3000' for local testing
      : 'https://golden-paw-vault.onrender.com';
      
  static const String adminUid = 'P8iffVqbUgetAVA4MdHVZ1CfvUv1';

  static const String apkDownloadUrl =
      'https://github.com/ludogx1-cpu/gp-vault/releases/latest/download/GoldenPaw-universal.apk';

  /// Golden Paw: Pet & Faucet on the Chrome Web Store.
  static const String chromeExtensionUrl =
      'https://chromewebstore.google.com/detail/jipbdgaalpfljnaboeoanbfhhbjpnfli';
}
