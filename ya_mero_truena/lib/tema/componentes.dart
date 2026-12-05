import 'dart:math' as math;

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'tema.dart';

class PaginaIOS extends StatelessWidget {
  final String titulo;
  final List<Widget> hijos;

  final Widget? accion;

  final String? tituloAnterior;

  final bool esPestana;

  final bool tituloGrande;

  final EdgeInsetsGeometry padding;
  final Future<void> Function()? alRefrescar;
  final Widget? inferior;

  const PaginaIOS({
    super.key,
    required this.titulo,
    required this.hijos,
    this.accion,
    this.tituloAnterior,
    this.esPestana = false,
    this.tituloGrande = true,
    this.padding = const EdgeInsets.fromLTRB(16, 8, 16, 32),
    this.alRefrescar,
    this.inferior,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final barraFondo = c.fondo.withValues(alpha: 0.88);
    final borde = Border(
      bottom: BorderSide(color: c.separador.withValues(alpha: 0.6), width: 0.5),
    );

    final Widget barra = tituloGrande
        ? CupertinoSliverNavigationBar(
            largeTitle: Text(titulo),
            previousPageTitle: tituloAnterior,
            automaticallyImplyLeading: !esPestana,
            transitionBetweenRoutes: false,
            trailing: accion,
            backgroundColor: barraFondo,
            border: null,
            stretch: true,
          )
        : SliverPersistentHeader(
            pinned: true,
            delegate: _BarraFijaDelegate(
              child: CupertinoNavigationBar(
                middle: Text(titulo),
                previousPageTitle: tituloAnterior,
                automaticallyImplyLeading: !esPestana,
                transitionBetweenRoutes: false,
                trailing: accion,
                backgroundColor: barraFondo,
                border: borde,
              ),
              alto: kMinInteractiveDimensionCupertino +
                  MediaQuery.paddingOf(context).top,
            ),
          );

    return Scaffold(
      backgroundColor: c.fondo,
      bottomNavigationBar: inferior,
      body: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(
            parent: BouncingScrollPhysics()),
        slivers: [
          barra,
          if (alRefrescar != null)
            CupertinoSliverRefreshControl(onRefresh: alRefrescar),
          SliverSafeArea(
            top: false,
            sliver: SliverPadding(
              padding: padding,
              sliver: SliverList(delegate: SliverChildListDelegate(hijos)),
            ),
          ),
        ],
      ),
    );
  }
}

class _BarraFijaDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double alto;
  _BarraFijaDelegate({required this.child, required this.alto});

  @override
  Widget build(context, shrinkOffset, overlapsContent) => child;
  @override
  double get maxExtent => alto;
  @override
  double get minExtent => alto;
  @override
  bool shouldRebuild(covariant _BarraFijaDelegate old) =>
      old.child != child || old.alto != alto;
}

class GrupoLista extends StatelessWidget {
  final String? titulo;
  final String? pie;
  final List<Widget> hijos;

  final double sangriaSeparador;

  const GrupoLista({
    super.key,
    this.titulo,
    this.pie,
    required this.hijos,
    this.sangriaSeparador = 56,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final filas = <Widget>[];
    for (int i = 0; i < hijos.length; i++) {
      filas.add(hijos[i]);
      if (i < hijos.length - 1) {
        filas.add(Padding(
          padding: EdgeInsets.only(left: sangriaSeparador),
          child: Container(height: 0.5, color: c.separador),
        ));
      }
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (titulo != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 7),
              child: Text(
                titulo!.toUpperCase(),
                style: TextStyle(
                  color: c.textoSecundario,
                  fontSize: 12.5,
                  letterSpacing: 0.1,
                ),
              ),
            ),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Material(
              color: c.superficie,
              child: Column(children: filas),
            ),
          ),
          if (pie != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 7, 16, 0),
              child: Text(
                pie!,
                style: TextStyle(
                  color: c.textoSecundario,
                  fontSize: 12.5,
                  height: 1.35,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class FilaLista extends StatelessWidget {
  final IconData? icono;
  final Color? colorIcono;
  final String titulo;
  final String? subtitulo;

  final String? valor;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool destructivo;
  final bool mostrarFlecha;

  const FilaLista({
    super.key,
    this.icono,
    this.colorIcono,
    required this.titulo,
    this.subtitulo,
    this.valor,
    this.trailing,
    this.onTap,
    this.destructivo = false,
    bool? mostrarFlecha,
  }) : mostrarFlecha = mostrarFlecha ?? (onTap != null && trailing == null);

  Widget _envolverTitulo(Widget w) => valor == null ? Expanded(child: w) : w;

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 50),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
          child: Row(
            children: [
              if (icono != null) ...[
                IconoCuadro(
                  icono: icono!,
                  color: destructivo ? c.peligro : (colorIcono ?? c.acento),
                ),
                const SizedBox(width: 14),
              ],
              _envolverTitulo(Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      titulo,
                      style: TextStyle(
                        color: destructivo ? c.peligro : c.texto,
                        fontSize: 16,
                        letterSpacing: -0.3,
                      ),
                    ),
                    if (subtitulo != null) ...[
                      const SizedBox(height: 2),
                      Text(
                        subtitulo!,
                        style: TextStyle(
                          color: c.textoSecundario,
                          fontSize: 13,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ],
                )),
              if (valor != null) ...[
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    valor!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.right,
                    style: TextStyle(color: c.textoSecundario, fontSize: 15),
                  ),
                ),
              ],
              if (trailing != null) ...[const SizedBox(width: 8), trailing!],
              if (mostrarFlecha) ...[
                const SizedBox(width: 6),
                Icon(CupertinoIcons.chevron_forward,
                    size: 17, color: c.textoTerciario),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class IconoCuadro extends StatelessWidget {
  final IconData icono;
  final Color color;
  final double tamano;

  const IconoCuadro({
    super.key,
    required this.icono,
    required this.color,
    this.tamano = 30,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final fondo =
        c.esOscuro && color == c.acento ? const Color(0xFF2B66B0) : color;
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(
        color: fondo,
        borderRadius: BorderRadius.circular(tamano * 0.24),
      ),
      child: Icon(icono, color: Colors.white, size: tamano * 0.6),
    );
  }
}

class IconoCirculo extends StatelessWidget {
  final IconData icono;
  final Color color;
  final double tamano;

  const IconoCirculo({
    super.key,
    required this.icono,
    required this.color,
    this.tamano = 44,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(color: c.tenue(color), shape: BoxShape.circle),
      child: Icon(icono, color: color, size: tamano * 0.5),
    );
  }
}

class Tarjeta extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color? color;
  final EdgeInsetsGeometry margen;

  const Tarjeta({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color,
    this.margen = const EdgeInsets.only(bottom: 12),
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Padding(
      padding: margen,
      child: Material(
        color: color ?? c.superficie,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: padding, child: child),
        ),
      ),
    );
  }
}

class TituloSeccion extends StatelessWidget {
  final String texto;
  final Widget? accion;
  const TituloSeccion(this.texto, {super.key, this.accion});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 12, 4, 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              texto,
              style: TextStyle(
                color: c.texto,
                fontSize: 20,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
          ),
          if (accion != null) accion!,
        ],
      ),
    );
  }
}

class Aviso extends StatelessWidget {
  final IconData icono;
  final String texto;
  final String? titulo;
  final Color color;

  const Aviso({
    super.key,
    required this.icono,
    required this.texto,
    required this.color,
    this.titulo,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.tenue(color),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icono, color: color, size: 20),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (titulo != null) ...[
                  Text(titulo!,
                      style: TextStyle(
                        color: c.texto,
                        fontWeight: FontWeight.w600,
                        fontSize: 14,
                      )),
                  const SizedBox(height: 3),
                ],
                Text(
                  texto,
                  style: TextStyle(color: c.texto, fontSize: 13.5, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class Pildora extends StatelessWidget {
  final String texto;
  final Color color;
  const Pildora(this.texto, {super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: c.tenue(color),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        texto,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class BarraProgreso extends StatelessWidget {
  final double valor;
  final Color color;
  final double alto;
  const BarraProgreso({
    super.key,
    required this.valor,
    required this.color,
    this.alto = 8,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return ClipRRect(
      borderRadius: BorderRadius.circular(alto),
      child: LinearProgressIndicator(
        value: valor.clamp(0.0, 1.0),
        minHeight: alto,
        backgroundColor: c.superficieAlta,
        valueColor: AlwaysStoppedAnimation(color),
      ),
    );
  }
}

class EstadoVacio extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;
  final Widget? accion;

  const EstadoVacio({
    super.key,
    required this.icono,
    required this.titulo,
    required this.texto,
    this.accion,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 56, horizontal: 24),
      child: Column(
        children: [
          Icon(icono, size: 48, color: c.textoTerciario),
          const SizedBox(height: 16),
          Text(
            titulo,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.texto,
              fontSize: 19,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            texto,
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textoSecundario, fontSize: 15, height: 1.4),
          ),
          if (accion != null) ...[const SizedBox(height: 20), accion!],
        ],
      ),
    );
  }
}

class EstadoVisual {
  final String etiqueta;
  final IconData icono;
  final Color color;
  const EstadoVisual(this.etiqueta, this.icono, this.color);

  static EstadoVisual de(BuildContext context, String? estado) {
    final c = AppColores.de(context);
    switch (estado) {
      case 'sano':
        return EstadoVisual(
            'Estado óptimo', CupertinoIcons.checkmark_seal_fill, c.exito);
      case 'falla_temprana':
        return EstadoVisual('Falla temprana',
            CupertinoIcons.exclamationmark_triangle_fill, c.advertencia);
      case 'falla_avanzada':
        return EstadoVisual(
            'Falla avanzada', CupertinoIcons.xmark_octagon_fill, c.peligro);
      case 'no_es_ventilador':
        return EstadoVisual(
            'No parece un ventilador', CupertinoIcons.ear, c.advertencia);
      case 'audio_invalido':
        return EstadoVisual(
            'Audio no válido', CupertinoIcons.mic_slash_fill, c.advertencia);
      case 'indeterminado':
        return EstadoVisual('Indeterminado',
            CupertinoIcons.question_circle_fill, c.textoSecundario);
      default:
        return EstadoVisual(
            'Sin diagnóstico', CupertinoIcons.question_circle_fill, c.textoSecundario);
    }
  }

  static bool esFalla(String? estado) =>
      estado == 'falla_temprana' || estado == 'falla_avanzada';
}

const _meses = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];

String formatearFecha(String? fechaIso) {
  if (fechaIso == null || fechaIso.isEmpty) return '';
  final f = DateTime.tryParse(fechaIso);
  if (f == null) return fechaIso;
  final hora =
      '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';
  return '${f.day} ${_meses[f.month - 1]} ${f.year}, $hora';
}

String fechaRelativa(String? fechaIso) {
  if (fechaIso == null || fechaIso.isEmpty) return '';
  final f = DateTime.tryParse(fechaIso);
  if (f == null) return fechaIso;
  final ahora = DateTime.now();
  final hoy = DateTime(ahora.year, ahora.month, ahora.day);
  final dia = DateTime(f.year, f.month, f.day);
  final hora =
      '${f.hour.toString().padLeft(2, '0')}:${f.minute.toString().padLeft(2, '0')}';
  final dif = hoy.difference(dia).inDays;
  if (dif == 0) return 'Hoy, $hora';
  if (dif == 1) return 'Ayer, $hora';
  if (f.year == ahora.year) return '${f.day} ${_meses[f.month - 1]}, $hora';
  return '${f.day} ${_meses[f.month - 1]} ${f.year}';
}

void mostrarMensaje(BuildContext context, String texto) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(texto)));
}

Future<bool> confirmar(
  BuildContext context, {
  required String titulo,
  String? mensaje,
  String textoConfirmar = 'Aceptar',
  bool destructivo = false,
}) async {
  final r = await showCupertinoDialog<bool>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(titulo),
      content: mensaje == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(mensaje),
            ),
      actions: [
        CupertinoDialogAction(
          onPressed: () => Navigator.pop(ctx, false),
          child: const Text('Cancelar'),
        ),
        CupertinoDialogAction(
          isDestructiveAction: destructivo,
          isDefaultAction: !destructivo,
          onPressed: () => Navigator.pop(ctx, true),
          child: Text(textoConfirmar),
        ),
      ],
    ),
  );
  return r ?? false;
}

Future<void> informar(
  BuildContext context, {
  required String titulo,
  required String mensaje,
  String boton = 'Entendido',
}) {
  return showCupertinoDialog<void>(
    context: context,
    barrierDismissible: true,
    builder: (ctx) => CupertinoAlertDialog(
      title: Text(titulo),
      content: Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(mensaje),
      ),
      actions: [
        CupertinoDialogAction(
          isDefaultAction: true,
          onPressed: () => Navigator.pop(ctx),
          child: Text(boton),
        ),
      ],
    ),
  );
}

Future<T?> elegirOpcion<T>(
  BuildContext context, {
  required String titulo,
  String? mensaje,
  required List<(T, String)> opciones,
  T? actual,
}) {
  return showCupertinoModalPopup<T>(
    context: context,
    builder: (ctx) => CupertinoActionSheet(
      title: Text(titulo),
      message: mensaje == null ? null : Text(mensaje),
      actions: [
        for (final o in opciones)
          CupertinoActionSheetAction(
            isDefaultAction: o.$1 == actual,
            onPressed: () => Navigator.pop(ctx, o.$1),
            child: Text(o.$1 == actual ? '${o.$2}  ✓' : o.$2),
          ),
      ],
      cancelButton: CupertinoActionSheetAction(
        onPressed: () => Navigator.pop(ctx),
        child: const Text('Cancelar'),
      ),
    ),
  );
}

class LogoApp extends StatelessWidget {
  final double tamano;
  const LogoApp({super.key, this.tamano = 96});

  @override
  Widget build(BuildContext context) => Image.asset(
        'assets/logo/logo_app.png',
        width: tamano,
        height: tamano,
        filterQuality: FilterQuality.medium,
        semanticLabel: 'Logo de YaMeroTruena',
      );
}

class LogoVentilador extends StatelessWidget {
  final double tamano;
  final Color? color;

  final Color? fondo;

  const LogoVentilador({super.key, this.tamano = 64, this.color, this.fondo});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final pintura = CustomPaint(
      size: Size.square(fondo == null ? tamano : tamano * 0.62),
      painter: _PintorVentilador(color ?? c.acento),
    );
    if (fondo == null) return pintura;
    return Container(
      width: tamano,
      height: tamano,
      decoration: BoxDecoration(color: fondo, shape: BoxShape.circle),
      alignment: Alignment.center,
      child: pintura,
    );
  }
}

class _PintorVentilador extends CustomPainter {
  final Color color;
  _PintorVentilador(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final centro = size.center(Offset.zero);
    final r = size.width / 2;
    final p = Paint()
      ..color = color
      ..isAntiAlias = true;

    canvas.saveLayer(Offset.zero & size, Paint());

    for (int i = 0; i < 3; i++) {
      canvas.save();
      canvas.translate(centro.dx, centro.dy);
      canvas.rotate(i * 2 * math.pi / 3 - math.pi / 2);
      final aspa = Path()
        ..moveTo(0, 0)
        ..cubicTo(r * 0.10, -r * 0.30, r * 0.62, -r * 0.62, r * 0.95, -r * 0.20)
        ..cubicTo(r * 1.02, r * 0.02, r * 0.78, r * 0.16, r * 0.50, r * 0.12)
        ..cubicTo(r * 0.30, r * 0.10, r * 0.12, r * 0.10, 0, 0)
        ..close();
      canvas.drawPath(aspa, p);
      canvas.restore();
    }

    canvas.drawCircle(centro, r * 0.22, p);
    canvas.drawCircle(
      centro,
      r * 0.09,
      Paint()
        ..blendMode = BlendMode.clear
        ..isAntiAlias = true,
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _PintorVentilador old) => old.color != color;
}
