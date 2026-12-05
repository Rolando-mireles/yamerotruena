import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../servicio_sesion.dart';
import '../../tema/componentes.dart';
import '../../tema/tema.dart';
import '../../google/boton_google.dart';
import '../principal/principal.dart';
import 'recuperar_contrasena.dart';
import 'registro.dart';
import 'verificar_correo.dart';

class InicioSesion extends StatefulWidget {
  const InicioSesion({super.key});

  @override
  State<InicioSesion> createState() => _InicioSesionState();
}

class _InicioSesionState extends State<InicioSesion> {
  final _form = GlobalKey<FormState>();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  final _focoContrasena = FocusNode();
  bool _ver = false;
  bool _cargando = false;

  @override
  void dispose() {
    _correo.dispose();
    _contrasena.dispose();
    _focoContrasena.dispose();
    super.dispose();
  }

  Future<void> _entrar() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() => _cargando = true);
    try {
      await ServicioSesion.iniciarSesion(
        correo: _correo.text,
        contrasena: _contrasena.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        CupertinoPageRoute(builder: (_) => const PantallaPrincipal()),
        (_) => false,
      );
    } on CorreoSinVerificar catch (e) {
      if (!mounted) return;
      mostrarMensaje(context, 'Confirma tu correo para entrar.');
      Navigator.push(
        context,
        CupertinoPageRoute(
          builder: (_) =>
              VerificarCorreoScreen(correo: e.correo, espera: e.espera),
        ),
      );
    } on ErrorSesion catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje);
    } catch (_) {
      if (mounted) mostrarMensaje(context, 'No se pudo iniciar sesión. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  void _olvide() {
    final correo = _correo.text.trim();
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => RecuperarContrasenaScreen(
          correoInicial:
              ServicioSesion.validarCorreo(correo) == null ? correo : '',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Scaffold(
      backgroundColor: c.fondo,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
            child: AutofillGroup(
              child: Form(
                key: _form,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 12),
                    const Center(child: LogoApp(tamano: 112)),
                    const SizedBox(height: 18),
                    Text(
                      'YaMeroTruena',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: c.texto,
                        fontSize: 30,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.8,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Escucha tu ventilador antes de que truene.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: c.textoSecundario, fontSize: 15),
                    ),
                    const SizedBox(height: 40),
                    TextFormField(
                      controller: _correo,
                      keyboardType: TextInputType.emailAddress,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.email],
                      autocorrect: false,
                      validator: ServicioSesion.validarCorreo,
                      onFieldSubmitted: (_) => _focoContrasena.requestFocus(),
                      decoration: const InputDecoration(
                        hintText: 'Correo electrónico',
                        prefixIcon: Icon(CupertinoIcons.envelope, size: 20),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _contrasena,
                      focusNode: _focoContrasena,
                      obscureText: !_ver,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.password],
                      validator: ServicioSesion.validarContrasena,
                      onFieldSubmitted: (_) => _entrar(),
                      decoration: InputDecoration(
                        hintText: 'Contraseña',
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
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: _olvide,
                        child: const Text('¿Olvidaste tu contraseña?',
                            style: TextStyle(fontSize: 14)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _cargando ? null : _entrar,
                      child: _cargando
                          ? const CupertinoActivityIndicator()
                          : const Text('Iniciar sesión'),
                    ),
                    const SeparadorO(),
                    const BotonGoogle(),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text('¿No tienes cuenta?',
                            style: TextStyle(
                                color: c.textoSecundario, fontSize: 15)),
                        TextButton(
                          onPressed: () => Navigator.push(
                            context,
                            CupertinoPageRoute(
                                builder: (_) => const RegistroScreen()),
                          ),
                          child: const Text('Crear cuenta',
                              style: TextStyle(fontWeight: FontWeight.w600)),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
