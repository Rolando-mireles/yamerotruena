import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:google_sign_in/google_sign_in.dart';

import 'config_google.dart';

class SesionGoogle {
  static Future<void>? _inicializado;

  static Future<void> inicializar() =>
      _inicializado ??= GoogleSignIn.instance.initialize(
        clientId: kIsWeb ? googleWebClientId : null,
        serverClientId: kIsWeb ? null : googleWebClientId,
      );

  static Future<void> cerrar() async {
    if (!googleConfigurado) return;
    try {
      await inicializar();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
  }
}
