import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../servicio_sesion.dart';
import '../../tema/componentes.dart';
import '../../tema/tema.dart';
import '../../google/boton_google.dart';
import 'verificar_correo.dart';

class RegistroScreen extends StatefulWidget {
  const RegistroScreen({super.key});

  @override
  State<RegistroScreen> createState() => _RegistroScreenState();
}

class _RegistroScreenState extends State<RegistroScreen> {
  final _form = GlobalKey<FormState>();
  final _nombre = TextEditingController();
  final _correo = TextEditingController();
  final _contrasena = TextEditingController();
  final _confirmar = TextEditingController();
  bool _ver = false;
  bool _acepta = false;
  bool _cargando = false;

  @override
  void dispose() {
    _nombre.dispose();
    _correo.dispose();
    _contrasena.dispose();
    _confirmar.dispose();
    super.dispose();
  }

  Future<void> _crear() async {
    FocusScope.of(context).unfocus();
    if (!(_form.currentState?.validate() ?? false)) return;
    if (!_acepta) {
      mostrarMensaje(context, 'Acepta los términos y la privacidad para continuar.');
      return;
    }
    setState(() => _cargando = true);
    try {
      await ServicioSesion.registrar(
        nombre: _nombre.text,
        correo: _correo.text,
        contrasena: _contrasena.text,
      );
    } on CorreoSinVerificar catch (e) {
      if (!mounted) return;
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
      if (mounted) mostrarMensaje(context, 'No se pudo crear la cuenta. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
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
          child: AutofillGroup(
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Crear cuenta',
                    style: TextStyle(
                      color: c.texto,
                      fontSize: 30,
                      fontWeight: FontWeight.w700,
                      letterSpacing: -0.8,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Guarda tu historial de análisis y tus ventiladores.',
                    style: TextStyle(color: c.textoSecundario, fontSize: 15),
                  ),
                  const SizedBox(height: 28),
                  TextFormField(
                    controller: _nombre,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    validator: ServicioSesion.validarNombre,
                    decoration: const InputDecoration(
                      hintText: 'Nombre completo',
                      prefixIcon: Icon(CupertinoIcons.person, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _correo,
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    autocorrect: false,
                    validator: ServicioSesion.validarCorreo,
                    decoration: const InputDecoration(
                      hintText: 'Correo electrónico',
                      prefixIcon: Icon(CupertinoIcons.envelope, size: 20),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _contrasena,
                    obscureText: !_ver,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.newPassword],
                    validator: ServicioSesion.validarContrasena,
                    decoration: InputDecoration(
                      hintText: 'Contraseña (mín. 6 caracteres)',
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
                    validator: (v) => v != _contrasena.text
                        ? 'Las contraseñas no coinciden'
                        : null,
                    onFieldSubmitted: (_) => _crear(),
                    decoration: const InputDecoration(
                      hintText: 'Confirmar contraseña',
                      prefixIcon: Icon(CupertinoIcons.lock_shield, size: 20),
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => setState(() => _acepta = !_acepta),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          _acepta
                              ? CupertinoIcons.checkmark_circle_fill
                              : CupertinoIcons.circle,
                          color: _acepta ? c.acento : c.textoTerciario,
                          size: 22,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Acepto los términos de uso y el aviso de privacidad. Los audios no se guardan: se analizan y se borran al instante.',
                            style: TextStyle(
                              color: c.textoSecundario,
                              fontSize: 13.5,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: _cargando ? null : _crear,
                    child: _cargando
                        ? const CupertinoActivityIndicator()
                        : const Text('Crear cuenta'),
                  ),
                  const SeparadorO(),
                  const BotonGoogle(),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
