import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../servicio_sesion.dart';
import '../../tema/componentes.dart';
import '../../tema/tema.dart';
import '../principal/principal.dart';

class VerificarCorreoScreen extends StatefulWidget {
  final String correo;

  final int espera;

  const VerificarCorreoScreen({
    super.key,
    required this.correo,
    this.espera = 60,
  });

  @override
  State<VerificarCorreoScreen> createState() => _VerificarCorreoScreenState();
}

class _VerificarCorreoScreenState extends State<VerificarCorreoScreen> {
  final _codigo = TextEditingController();
  final _foco = FocusNode();
  bool _cargando = false;
  bool _reenviando = false;

  @override
  void initState() {
    super.initState();
    _codigo.addListener(() {
      setState(() {});
      if (_codigo.text.length == 6 && !_cargando) _confirmar();
    });
  }

  @override
  void dispose() {
    _codigo.dispose();
    _foco.dispose();
    super.dispose();
  }

  Future<void> _confirmar() async {
    if (_codigo.text.length != 6) {
      mostrarMensaje(context, 'Escribe los 6 dígitos del código');
      return;
    }
    setState(() => _cargando = true);
    try {
      await ServicioSesion.verificarCorreo(
        correo: widget.correo,
        codigo: _codigo.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        CupertinoPageRoute(builder: (_) => const PantallaPrincipal()),
        (_) => false,
      );
    } on ErrorSesion catch (e) {
      if (!mounted) return;
      mostrarMensaje(context, e.mensaje);
      _codigo.clear();
      _foco.requestFocus();
    } catch (_) {
      if (mounted) mostrarMensaje(context, 'No se pudo confirmar. Intenta de nuevo.');
    } finally {
      if (mounted) setState(() => _cargando = false);
    }
  }

  Future<int> _reenviar() async {
    setState(() => _reenviando = true);
    try {
      final espera = await ServicioSesion.reenviarCodigo(
        correo: widget.correo,
        proposito: PropositoCodigo.registro,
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

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Scaffold(
      backgroundColor: c.fondo,
      appBar: CupertinoNavigationBar(
        previousPageTitle: 'Atrás',
        backgroundColor: c.fondo,
        border: null,
        transitionBetweenRoutes: false,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: c.tenue(c.acento),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(CupertinoIcons.envelope_badge,
                      color: c.acento, size: 34),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'Revisa tu correo',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.texto,
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                ),
              ),
              const SizedBox(height: 8),
              Text.rich(
                TextSpan(children: [
                  const TextSpan(text: 'Escribe el código de 6 dígitos que mandamos a '),
                  TextSpan(
                    text: widget.correo,
                    style: TextStyle(
                        color: c.texto, fontWeight: FontWeight.w600),
                  ),
                  const TextSpan(text: '.'),
                ]),
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: c.textoSecundario, fontSize: 15, height: 1.4),
              ),
              const SizedBox(height: 28),
              CampoCodigo(
                controlador: _codigo,
                foco: _foco,
                habilitado: !_cargando,
              ),
              const SizedBox(height: 24),
              FilledButton(
                onPressed: _cargando ? null : _confirmar,
                child: _cargando
                    ? const CupertinoActivityIndicator()
                    : const Text('Confirmar'),
              ),
              const SizedBox(height: 12),
              BotonReenviar(
                esperaInicial: widget.espera,
                ocupado: _reenviando,
                alTocar: _reenviar,
              ),
              const SizedBox(height: 16),
              Text(
                '¿No te llega? Revisa la carpeta de spam o "Promociones". '
                'El código vence en 15 minutos.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: c.textoTerciario, fontSize: 13, height: 1.4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CampoCodigo extends StatelessWidget {
  final TextEditingController controlador;
  final FocusNode foco;
  final bool habilitado;

  const CampoCodigo({
    super.key,
    required this.controlador,
    required this.foco,
    this.habilitado = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final texto = controlador.text;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => foco.requestFocus(),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Opacity(
            opacity: 0,
            child: SizedBox(
              height: 56,
              child: TextField(
                controller: controlador,
                focusNode: foco,
                enabled: habilitado,
                autofocus: true,
                keyboardType: TextInputType.number,
                autofillHints: const [AutofillHints.oneTimeCode],
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(6),
                ],
                showCursor: false,
                enableInteractiveSelection: false,
              ),
            ),
          ),
          IgnorePointer(
            child: ListenableBuilder(
              listenable: foco,
              builder: (context, _) => Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (int i = 0; i < 6; i++) ...[
                    if (i == 3) const SizedBox(width: 10),
                    _casilla(c, i < texto.length ? texto[i] : '',
                        foco.hasFocus && i == texto.length.clamp(0, 5)),
                    if (i != 5 && i != 2) const SizedBox(width: 8),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _casilla(AppColores c, String digito, bool activa) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 44,
      height: 56,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: c.superficie,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: activa ? c.acento : c.separador,
          width: activa ? 2 : 1,
        ),
      ),
      child: Text(
        digito,
        style: TextStyle(
          color: c.texto,
          fontSize: 26,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class BotonReenviar extends StatefulWidget {
  final int esperaInicial;
  final bool ocupado;

  final Future<int> Function() alTocar;

  const BotonReenviar({
    super.key,
    required this.esperaInicial,
    required this.alTocar,
    this.ocupado = false,
  });

  @override
  State<BotonReenviar> createState() => _BotonReenviarState();
}

class _BotonReenviarState extends State<BotonReenviar> {
  Timer? _reloj;
  int _restante = 0;

  @override
  void initState() {
    super.initState();
    _iniciar(widget.esperaInicial);
  }

  void _iniciar(int segundos) {
    _reloj?.cancel();
    setState(() => _restante = segundos);
    if (segundos <= 0) return;
    _reloj = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _restante--);
      if (_restante <= 0) t.cancel();
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final puede = _restante <= 0 && !widget.ocupado;
    return TextButton(
      onPressed: puede ? () async => _iniciar(await widget.alTocar()) : null,
      child: widget.ocupado
          ? const CupertinoActivityIndicator()
          : Text(
              _restante > 0
                  ? 'Reenviar código en $_restante s'
                  : 'Reenviar código',
              style: const TextStyle(fontSize: 15),
            ),
    );
  }
}
