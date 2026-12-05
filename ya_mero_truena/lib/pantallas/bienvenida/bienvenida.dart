import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../tema/componentes.dart';
import '../../tema/tema.dart';

class BienvenidaScreen extends StatefulWidget {
  final VoidCallback alTerminar;

  final String textoFinal;

  const BienvenidaScreen({
    super.key,
    required this.alTerminar,
    this.textoFinal = 'Comenzar',
  });

  @override
  State<BienvenidaScreen> createState() => _BienvenidaScreenState();
}

class _BienvenidaScreenState extends State<BienvenidaScreen> {
  final _paginas = PageController();
  int _actual = 0;
  static const _total = 4;

  @override
  void dispose() {
    _paginas.dispose();
    super.dispose();
  }

  void _siguiente() {
    if (_actual == _total - 1) {
      widget.alTerminar();
      return;
    }
    _paginas.nextPage(
      duration: const Duration(milliseconds: 320),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final ultima = _actual == _total - 1;
    return Scaffold(
      backgroundColor: c.fondo,
      body: SafeArea(
        child: Column(
          children: [
            SizedBox(
              height: 48,
              child: Align(
                alignment: Alignment.centerRight,
                child: AnimatedOpacity(
                  duration: const Duration(milliseconds: 200),
                  opacity: ultima ? 0 : 1,
                  child: TextButton(
                    onPressed: ultima ? null : widget.alTerminar,
                    child: const Text('Omitir', style: TextStyle(fontSize: 16)),
                  ),
                ),
              ),
            ),
            Expanded(
              child: PageView(
                controller: _paginas,
                onPageChanged: (i) => setState(() => _actual = i),
                children: const [
                  _PaginaInicio(),
                  _PaginaVision(),
                  _PaginaAnalisis(),
                  _PaginaGrabar(),
                ],
              ),
            ),
            _Puntos(actual: _actual, total: _total),
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 18, 24, 20),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _siguiente,
                  child: Text(ultima ? widget.textoFinal : 'Siguiente'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pagina extends StatelessWidget {
  final Widget ilustracion;
  final String titulo;
  final String texto;
  final Widget? extra;

  const _Pagina({
    required this.ilustracion,
    required this.titulo,
    required this.texto,
    this.extra,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return LayoutBuilder(
      builder: (context, caja) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: caja.maxHeight),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ilustracion,
              const SizedBox(height: 26),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.texto,
                  fontSize: 27,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                  height: 1.15,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                texto,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.textoSecundario,
                  fontSize: 16,
                  height: 1.45,
                ),
              ),
              if (extra != null) ...[const SizedBox(height: 22), extra!],
              const SizedBox(height: 12),
            ],
          ),
        ),
      ),
    );
  }
}

class _IconoGrande extends StatelessWidget {
  final IconData icono;
  final Color color;
  const _IconoGrande(this.icono, this.color);

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Container(
      width: 112,
      height: 112,
      decoration: BoxDecoration(color: c.tenue(color), shape: BoxShape.circle),
      child: Icon(icono, size: 52, color: color),
    );
  }
}

class _PaginaInicio extends StatelessWidget {
  const _PaginaInicio();

  @override
  Widget build(BuildContext context) => const _Pagina(
        ilustracion: LogoApp(tamano: 150),
        titulo: 'Bienvenido a YaMeroTruena',
        texto:
            'Escucha tu ventilador antes de que truene. Graba unos segundos de su sonido y te decimos si algo anda mal, qué tan grave es y qué hacer para arreglarlo.',
      );
}

class _PaginaVision extends StatelessWidget {
  const _PaginaVision();

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return _Pagina(
      ilustracion: const _IconoGrande(CupertinoIcons.heart_fill, Color(0xFFFF2D55)),
      titulo: 'Hecha para todos',
      texto:
          'Nuestra visión es que cualquier persona pueda detectar y resolver las fallas de sus ventiladores sin gastar. Por eso YaMeroTruena es y será gratuita.',
      extra: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final (icono, texto) in const [
            (CupertinoIcons.gift_fill, 'Gratis'),
            (CupertinoIcons.nosign, 'Sin anuncios'),
            (CupertinoIcons.creditcard, 'Sin suscripciones'),
            (CupertinoIcons.device_phone_portrait, 'Solo tu celular'),
          ])
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: c.superficie,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icono, size: 16, color: c.acento),
                  const SizedBox(width: 6),
                  Text(texto,
                      style: TextStyle(
                          color: c.texto,
                          fontSize: 14,
                          fontWeight: FontWeight.w600)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _PaginaAnalisis extends StatelessWidget {
  const _PaginaAnalisis();

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return _Pagina(
      ilustracion:
          const _IconoGrande(CupertinoIcons.waveform_path_ecg, Color(0xFF007AFF)),
      titulo: 'Sencilla por fuera,\nseria por dentro',
      texto:
          'No pretende reemplazar a los equipos profesionales de análisis de vibraciones ni la revisión de un técnico. Pero detrás de cada grabación hay un análisis a fondo que no tiene nada que envidiarle a otras apps de diagnóstico:',
      extra: Container(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        decoration: BoxDecoration(
          color: c.superficie,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          children: [
            for (final texto in const [
              'Descompone el sonido en sus frecuencias.',
              'Busca los golpeteos típicos de un rodamiento dañado.',
              'Detecta aspas desbalanceadas, piezas flojas y desgaste.',
              'Aprende la "huella" de tu ventilador y la compara con tus análisis anteriores.',
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Icon(CupertinoIcons.checkmark_circle_fill,
                          size: 18, color: c.exito),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(texto,
                          style: TextStyle(
                              color: c.texto, fontSize: 14.5, height: 1.35)),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _PaginaGrabar extends StatelessWidget {
  const _PaginaGrabar();

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    Widget fila(IconData icono, Color color, String titulo, String texto) =>
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconoCuadro(icono: icono, color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(titulo,
                        style: TextStyle(
                            color: c.texto,
                            fontSize: 15,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(height: 2),
                    Text(texto,
                        style: TextStyle(
                            color: c.textoSecundario,
                            fontSize: 13.5,
                            height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
        );

    return _Pagina(
      ilustracion: const _IconoGrande(CupertinoIcons.mic_fill, Color(0xFF34C759)),
      titulo: 'Para un buen resultado',
      texto: 'Sigue estos consejos al grabar:',
      extra: Column(
        children: [
          fila(CupertinoIcons.speaker_slash_fill, const Color(0xFF5856D6),
              'Lugar silencioso', 'Apaga la tele, la música y otros aparatos.'),
          fila(CupertinoIcons.scope, const Color(0xFF007AFF), 'A unos 10 cm del motor',
              'Por detrás o de lado, nunca frente a las aspas.'),
          fila(CupertinoIcons.hand_raised_fill, const Color(0xFFFF9500),
              'Teléfono quieto', 'Sin moverlo ni tapar el micrófono.'),
          fila(CupertinoIcons.timer, const Color(0xFF34C759), '5 a 10 segundos',
              'Es suficiente para un análisis completo.'),
          fila(CupertinoIcons.exclamationmark_shield_fill, const Color(0xFFFF3B30),
              'Tu seguridad primero',
              'Desconecta el ventilador antes de revisarlo o repararlo.'),
        ],
      ),
    );
  }
}

class _Puntos extends StatelessWidget {
  final int actual;
  final int total;
  const _Puntos({required this.actual, required this.total});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (int i = 0; i < total; i++)
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            margin: const EdgeInsets.symmetric(horizontal: 4),
            width: i == actual ? 22 : 8,
            height: 8,
            decoration: BoxDecoration(
              color: i == actual ? c.acento : c.separador,
              borderRadius: BorderRadius.circular(4),
            ),
          ),
      ],
    );
  }
}
