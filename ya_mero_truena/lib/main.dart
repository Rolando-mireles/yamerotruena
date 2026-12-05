import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'avatar.dart';
import 'pantallas/bienvenida/bienvenida.dart';
import 'pantallas/inicio_sesion/inicio_sesion.dart';
import 'pantallas/principal/principal.dart';
import 'preferencias.dart';
import 'servicio_avisos.dart';
import 'servicio_sesion.dart';
import 'tema/tema.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Future.wait([
    ServicioSesion.inicializar(),
    ControladorTema.inicializar(),
    Preferencias.inicializar(),
  ]);
  await ServicioAvatar.inicializar();
  ServicioSesion.sesionExpirada.addListener(() {
    navegador.currentState?.pushAndRemoveUntil(
      CupertinoPageRoute(builder: (_) => const InicioSesion()),
      (_) => false,
    );
  });
  runApp(const YaMeroTruenaApp());
  ServicioAvisos.inicializar();
}

void _terminarBienvenida() {
  Preferencias.bienvenidaVista = true;
  Preferencias.guardar();
  navegador.currentState?.pushReplacement(
    PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, __, ___) => ServicioSesion.haySesion
          ? const PantallaPrincipal()
          : const InicioSesion(),
      transitionsBuilder: (_, animacion, __, hijo) =>
          FadeTransition(opacity: animacion, child: hijo),
    ),
  );
}

final navegador = GlobalKey<NavigatorState>();

class YaMeroTruenaApp extends StatelessWidget {
  const YaMeroTruenaApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ThemeMode>(
      valueListenable: ControladorTema.modo,
      builder: (context, modo, _) => MaterialApp(
        title: 'YaMeroTruena',
        navigatorKey: navegador,
        debugShowCheckedModeBanner: false,
        theme: construirTema(Brightness.light),
        darkTheme: construirTema(Brightness.dark),
        themeMode: modo,
        locale: const Locale('es', 'MX'),
        supportedLocales: const [Locale('es', 'MX'), Locale('es')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,

        builder: (context, child) {
          final mq = MediaQuery.of(context);
          final c = AppColores.de(context);
          return MediaQuery(
            data: mq.copyWith(
              textScaler: mq.textScaler.clamp(
                minScaleFactor: 0.85,
                maxScaleFactor: 1.2,
              ),
            ),
            child: ColoredBox(
              color: c.esOscuro ? const Color(0xFF0A0A0A) : const Color(0xFFE4E4EA),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: child ?? const SizedBox.shrink(),
                ),
              ),
            ),
          );
        },

        home: !Preferencias.bienvenidaVista
            ? BienvenidaScreen(alTerminar: _terminarBienvenida)
            : ServicioSesion.haySesion
                ? const PantallaPrincipal()
                : const InicioSesion(),
      ),
    );
  }
}
