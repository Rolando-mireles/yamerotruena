import 'package:flutter/widgets.dart';
import 'package:google_sign_in_web/web_only.dart' as web;

Widget botonGoogleWeb({required double ancho, required bool oscuro}) =>
    web.renderButton(
      configuration: web.GSIButtonConfiguration(
        type: web.GSIButtonType.standard,
        theme: oscuro ? web.GSIButtonTheme.filledBlack : web.GSIButtonTheme.outline,
        size: web.GSIButtonSize.large,
        text: web.GSIButtonText.continueWith,
        shape: web.GSIButtonShape.pill,
        minimumWidth: ancho.clamp(200, 400),
        locale: 'es',
      ),
    );
