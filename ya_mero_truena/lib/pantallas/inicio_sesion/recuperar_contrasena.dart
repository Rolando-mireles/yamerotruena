import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../servicio_sesion.dart';
import '../../tema/componentes.dart';
import '../../tema/tema.dart';
import '../principal/principal.dart';
import 'verificar_correo.dart';

class RecuperarContrasenaScreen extends StatefulWidget {
  final String correoInicial;
  const RecuperarContrasenaScreen({super.key, this.correoInicial = ''});

  @override
  State<RecuperarContrasenaScreen> createState() =>
      _RecuperarContrasenaScreenState();
}

class _RecuperarContrasenaScreenState extends State<RecuperarContrasenaScreen> {
  final _formCorreo = GlobalKey<FormState>();
  final _formNueva = GlobalKey<FormState>();
  late final _correo = TextEditingController(text: widget.correoInicial);
  final _codigo = TextEditingController();
  final _focoCodigo = FocusNode();
  final _nueva = TextEditingController();
  final _confirmar = TextEditingController();
  bool _ver = false;
  bool _cargando = false;
  bool _reenviando = false;

  String? _correoEnviado;
  int _espera = 60;

  @override
  void initState() {
    super.initState();
    _codigo.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _correo.dispose();
    _codigo.dispose();
    _focoCodigo.dispose();
    _nueva.dispose();
    _confirmar.dispose();
    super.dispose();
  }

  Future<void> _pedirCodigo() async {
    FocusScope.of(context).unfocus();
    if (!(_formCorreo.currentState?.validate() ?? false)) return;
    setState(() => _cargando = true);
    try {
      final correo = _correo.text.trim().toLowerCase();
      final espera = await ServicioSesion.solicitarRecuperacion(correo);
      if (!mounted) return;
      setState(() {
        _correoEnviado = correo;
        _espera = espera;
      });
    } on ErrorSesion catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje);
    } catch (_) {
      if (mounted) mostrarMensaje(context, 'No se pudo mandar el código. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<int> _reenviar() async {
    setState(() => _reenviando = true);
    try {
      final espera = await ServicioSesion.reenviarCodigo(
        correo: _correoEnviado!,
        proposito: PropositoCodigo.recuperar,
      );
      if (mounted) mostrarMensaje(context, 'Te mandamos un código nuevo.');
      return espera;
    } on ErrorSesion catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje);
      return 0;
    } finally {
      if (mounted) setState(() => _reenviando = false);
    }
  }

  Future<void> _cambiar() async {
    FocusScope.of(context).unfocus();
    if (_codigo.text.length != 6) {
      mostrarMensaje(context, 'Escribe los 6 dígitos del código');
      return;
    }
    if (!(_formNueva.currentState?.validate() ?? false)) return;
    setState(() => _cargando = true);
    try {
      await ServicioSesion.restablecerContrasena(
        correo: _correoEnviado!,
        codigo: _codigo.text,
        nueva: _nueva.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        CupertinoPageRoute(builder: (_) => const PantallaPrincipal()),
        (_) => false,
      );
      mostrarMensaje(context, 'Listo, tu contraseña se cambió.');
    } on ErrorSesion catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje);
    } catch (_) {
      if (mounted) mostrarMensaje(context, 'No se pudo cambiar la contraseña. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final paso2 = _correoEnviado != null;
    return Scaffold(
      backgroundColor: c.fondo,
      appBar: CupertinoNavigationBar(
        previousPageTitle: 'Iniciar sesión',
        backgroundColor: c.fondo,
        border: null,
        transitionBetweenRoutes: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 220),
            child: paso2 ? _pasoCodigo(c) : _pasoCorreo(c),
          ),
        ),
      ),
    );
  }

  Widget _titulo(AppColores c, String titulo, Widget subtitulo) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            titulo,
            style: TextStyle(
              color: c.texto,
              fontSize: 30,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.8,
            ),
          ),
          const SizedBox(height: 6),
          DefaultTextStyle.merge(
            style: TextStyle(color: c.textoSecundario, fontSize: 15, height: 1.4),
            child: subtitulo,
          ),
          const SizedBox(height: 28),
        ],
      );

  Widget _pasoCorreo(AppColores c) {
    return Form(
      key: _formCorreo,
      child: Column(
        key: const ValueKey('correo'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _titulo(
            c,
            'Recuperar contraseña',
            const Text(
                'Escribe el correo de tu cuenta y te mandaremos un código para crear una contraseña nueva.'),
          ),
          TextFormField(
            controller: _correo,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.email],
            autocorrect: false,
            autofocus: widget.correoInicial.isEmpty,
            validator: ServicioSesion.validarCorreo,
            onFieldSubmitted: (_) => _pedirCodigo(),
            decoration: const InputDecoration(
              hintText: 'Correo electrónico',
              prefixIcon: Icon(CupertinoIcons.envelope, size: 20),
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _cargando ? null : _pedirCodigo,
            child: _cargando
                ? const CupertinoActivityIndicator()
                : const Text('Enviar código'),
          ),
        ],
      ),
    );
  }

  Widget _pasoCodigo(AppColores c) {
    return Form(
      key: _formNueva,
      child: Column(
        key: const ValueKey('codigo'),
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _titulo(
            c,
            'Crea tu contraseña',
            Text.rich(TextSpan(children: [
              const TextSpan(text: 'Escribe el código que mandamos a '),
              TextSpan(
                text: _correoEnviado,
                style: TextStyle(color: c.texto, fontWeight: FontWeight.w600),
              ),
              const TextSpan(text: ' y tu contraseña nueva.'),
            ])),
          ),
          CampoCodigo(
            controlador: _codigo,
            foco: _focoCodigo,
            habilitado: !_cargando,
          ),
          BotonReenviar(
            esperaInicial: _espera,
            ocupado: _reenviando,
            alTocar: _reenviar,
          ),
          const SizedBox(height: 12),
          AutofillGroup(
            child: Column(
              children: [
                TextFormField(
                  controller: _nueva,
                  obscureText: !_ver,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.newPassword],
                  validator: ServicioSesion.validarContrasena,
                  decoration: InputDecoration(
                    hintText: 'Contraseña nueva (mín. 6 caracteres)',
                    prefixIcon: const Icon(CupertinoIcons.lock, size: 20),
                    suffixIcon: IconButton(
                      tooltip: _ver ? 'Ocultar' : 'Mostrar',
                      icon: Icon(
                        _ver ? CupertinoIcons.eye_slash : CupertinoIcons.eye,
                        size: 20,
                      ),
                      onPressed: () => setState(() => _ver = !_ver),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _confirmar,
                  obscureText: !_ver,
                  textInputAction: TextInputAction.done,
                  validator: (v) =>
                      v != _nueva.text ? 'Las contraseñas no coinciden' : null,
                  onFieldSubmitted: (_) => _cambiar(),
                  decoration: const InputDecoration(
                    hintText: 'Confirmar contraseña',
                    prefixIcon: Icon(CupertinoIcons.lock_shield, size: 20),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _cargando ? null : _cambiar,
            child: _cargando
                ? const CupertinoActivityIndicator()
                : const Text('Cambiar contraseña'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _cargando
                ? null
                : () => setState(() {
                      _correoEnviado = null;
                      _codigo.clear();
                    }),
            child: const Text('Usar otro correo'),
          ),
        ],
      ),
    );
  }
}
