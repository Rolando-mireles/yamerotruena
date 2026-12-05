import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';

import '../pantallas/principal/principal.dart';
import '../servicio_sesion.dart';
import '../tema/componentes.dart';
import '../tema/tema.dart';
import 'boton_web_stub.dart' if (dart.library.js_interop) 'boton_web.dart';
import 'config_google.dart';
import 'sesion_google.dart';

class BotonGoogle extends StatefulWidget {
  const BotonGoogle({super.key});

  @override
  State<BotonGoogle> createState() => _BotonGoogleState();
}

class _BotonGoogleState extends State<BotonGoogle> {
  StreamSubscription<GoogleSignInAuthenticationEvent>? _eventos;
  bool _cargando = false;

  @override
  void initState() {
    super.initState();
    if (!googleConfigurado) return;
    SesionGoogle.inicializar().then((_) {
      if (!mounted) return;
      _eventos = GoogleSignIn.instance.authenticationEvents.listen(
        _alEvento,
        onError: _alError,
      );
      setState(() {});
    }).catchError((Object e) {
      debugPrint('[YMT] Google no se pudo inicializar: $e');
    });
  }

  @override
  void dispose() {
    _eventos?.cancel();
    super.dispose();
  }

  Future<void> _alEvento(GoogleSignInAuthenticationEvent evento) async {
    if (evento is! GoogleSignInAuthenticationEventSignIn || _cargando) return;
    final idToken = evento.user.authentication.idToken;
    if (idToken == null) {
      if (mounted) mostrarMensaje(context, 'Google no mandó tus datos. Intenta de nuevo.');
      return;
    }
    setState(() => _cargando = true);
    try {
      await ServicioSesion.entrarConGoogle(idToken);
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        CupertinoPageRoute(builder: (_) => const PantallaPrincipal()),
        (_) => false,
      );
    } on ErrorSesion catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje);
      unawaited(GoogleSignIn.instance.signOut());
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _alError(Object e) {
    if (e is GoogleSignInException && e.code == GoogleSignInExceptionCode.canceled) {
      return;
    }
    debugPrint('[YMT] Error de Google: $e');
    if (mounted) mostrarMensaje(context, 'No se pudo entrar con Google. Intenta de nuevo.');
  }

  Future<void> _tocar() async {
    try {
      await SesionGoogle.inicializar();
      await GoogleSignIn.instance.authenticate();
    } catch (e) {
      _alError(e);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!googleConfigurado) return const SizedBox.shrink();
    final c = AppColores.de(context);
    final oscuro = Theme.of(context).brightness == Brightness.dark;

    if (_cargando) {
      return const SizedBox(
        height: 50,
        child: Center(child: CupertinoActivityIndicator()),
      );
    }

    if (kIsWeb) {
      return SizedBox(
        height: 50,
        child: _eventos == null
            ? const SizedBox.shrink()
            : LayoutBuilder(
                builder: (context, caja) => Center(
                  child: botonGoogleWeb(ancho: caja.maxWidth, oscuro: oscuro),
                ),
              ),
      );
    }

    return OutlinedButton(
      onPressed: _tocar,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size.fromHeight(50),
        backgroundColor: c.superficie,
        foregroundColor: c.texto,
        side: BorderSide(color: c.separador),
        shape: const StadiumBorder(),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const LogoGoogle(tamano: 20),
          const SizedBox(width: 10),
          Text(
            'Continuar con Google',
            style: TextStyle(
              color: c.texto,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class SeparadorO extends StatelessWidget {
  const SeparadorO({super.key});

  @override
  Widget build(BuildContext context) {
    if (!googleConfigurado) return const SizedBox.shrink();
    final c = AppColores.de(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        children: [
          Expanded(child: Divider(color: c.separador, height: 1)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Text('o', style: TextStyle(color: c.textoTerciario, fontSize: 14)),
          ),
          Expanded(child: Divider(color: c.separador, height: 1)),
        ],
      ),
    );
  }
}

class LogoGoogle extends StatelessWidget {
  final double tamano;
  const LogoGoogle({super.key, this.tamano = 20});

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(tamano), painter: _PintorG());
}

class _PintorG extends CustomPainter {
  @override
  void paint(Canvas canvas, Size s) {
    final grosor = s.width * 0.2;
    final r = (s.width - grosor) / 2;
    final centro = Offset(s.width / 2, s.height / 2);
    final rect = Rect.fromCircle(center: centro, radius: r);
    Paint pincel(Color c) => Paint()
      ..color = c
      ..style = PaintingStyle.stroke
      ..strokeWidth = grosor;
    const azul = Color(0xFF4285F4), verde = Color(0xFF34A853);
    const amarillo = Color(0xFFFBBC05), rojo = Color(0xFFEA4335);
    double g(double grados) => grados * math.pi / 180;
    canvas.drawArc(rect, g(-40), g(-100), false, pincel(rojo));
    canvas.drawArc(rect, g(-140), g(-80), false, pincel(amarillo));
    canvas.drawArc(rect, g(140), g(-100), false, pincel(verde));
    canvas.drawArc(rect, g(40), g(-40), false, pincel(azul));
    canvas.drawRect(
      Rect.fromLTWH(centro.dx, centro.dy - grosor / 2, r + grosor / 2, grosor),
      Paint()..color = azul,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
