import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../graficas_resultado.dart';
import '../../resultado_analisis.dart';
import '../../tema/componentes.dart';
import '../../tema/tema.dart';

class _Punto {
  final Map<String, dynamic> registro;
  final DateTime fecha;
  final double valor;
  final double temprana;
  final double avanzada;
  const _Punto(
      this.registro, this.fecha, this.valor, this.temprana, this.avanzada);
}

class _Serie {
  final String id;
  final String nombre;
  final List<_Punto> puntos;
  const _Serie(this.id, this.nombre, this.puntos);
}

const _maxPuntos = 12;

const _cambioNotable = 8;

const _meses = [
  'ene', 'feb', 'mar', 'abr', 'may', 'jun',
  'jul', 'ago', 'sep', 'oct', 'nov', 'dic',
];
String _diaMes(DateTime f) => '${f.day} ${_meses[f.month - 1]}';

List<_Serie> _series(List<Map<String, dynamic>> historial) {
  final porId = <String, List<_Punto>>{};
  final nombres = <String, String>{};
  for (final r in historial) {
    if (luzDeEstado(r['estado']?.toString()) == null) continue;
    final fecha = DateTime.tryParse(r['fechaIso']?.toString() ?? '');
    final datos = r['datosAnalisis'];
    final dano =
        danoDeAnalisis(datos is Map ? Map<String, dynamic>.from(datos) : null);
    if (fecha == null || dano == null) continue;
    final id = r['ventiladorId']?.toString() ?? 'ventilador-1';
    nombres.putIfAbsent(
        id, () => r['ventiladorNombre']?.toString() ?? 'Mi ventilador');
    porId.putIfAbsent(id, () => []).add(_Punto(
          r,
          fecha,
          dano.valor.clamp(0, 100).toDouble(),
          dano.temprana,
          dano.avanzada,
        ));
  }
  return [
    for (final e in porId.entries)
      _Serie(
        e.key,
        nombres[e.key]!,
        (e.value..sort((a, b) => a.fecha.compareTo(b.fecha))).reversed
            .take(_maxPuntos)
            .toList()
            .reversed
            .toList(),
      ),
  ];
}

class TarjetaEvolucion extends StatefulWidget {
  final List<Map<String, dynamic>> historial;
  const TarjetaEvolucion({super.key, required this.historial});

  static bool hayDatos(List<Map<String, dynamic>> historial) =>
      _series(historial).isNotEmpty;

  @override
  State<TarjetaEvolucion> createState() => _TarjetaEvolucionState();
}

class _TarjetaEvolucionState extends State<TarjetaEvolucion> {
  String? _elegido;

  void _abrir(_Punto p) => Navigator.push(
        context,
        CupertinoPageRoute(
          builder: (_) => ResultadoAnalisisScreen.desdeRegistro(p.registro),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final series = _series(widget.historial);
    if (series.isEmpty) return const SizedBox.shrink();
    final serie =
        series.firstWhere((s) => s.id == _elegido, orElse: () => series.first);
    final puntos = serie.puntos;

    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (series.length > 1) ...[
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final s in series)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: _Chip(
                        texto: s.nombre,
                        elegido: s.id == serie.id,
                        onTap: () => setState(() => _elegido = s.id),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
          ] else ...[
            Text(serie.nombre,
                style: TextStyle(
                    color: c.texto,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
          ],
          if (puntos.length < 2)
            _SoloUno(punto: puntos.first)
          else ...[
            _Tendencia(puntos: puntos),
            const SizedBox(height: 16),
            _Grafica(puntos: puntos, alTocar: _abrir),
            const SizedBox(height: 10),
            Wrap(
              spacing: 14,
              runSpacing: 4,
              children: [
                for (final (color, texto) in const [
                  (ColoresSemaforo.verde, 'Sano'),
                  (ColoresSemaforo.amarillo, 'Falla temprana'),
                  (ColoresSemaforo.rojo, 'Falla avanzada'),
                ])
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 9,
                        height: 9,
                        decoration:
                            BoxDecoration(color: color, shape: BoxShape.circle),
                      ),
                      const SizedBox(width: 5),
                      Text(texto,
                          style: TextStyle(
                              color: c.textoSecundario, fontSize: 12)),
                    ],
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              'Cada punto es un análisis (nivel de daño de 0 a 100). Toca uno para abrirlo.',
              style: TextStyle(
                  color: c.textoTerciario, fontSize: 12, height: 1.35),
            ),
          ],
        ],
      ),
    );
  }
}

class _Tendencia extends StatelessWidget {
  final List<_Punto> puntos;
  const _Tendencia({required this.puntos});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final ultimo = puntos.last;
    final previo = puntos[puntos.length - 2];
    final dif = (ultimo.valor - previo.valor).round();

    final (IconData icono, Color color, String titulo) = dif >= _cambioNotable
        ? (CupertinoIcons.arrow_up_right, c.peligro, 'Va empeorando')
        : dif <= -_cambioNotable
            ? (CupertinoIcons.arrow_down_right, c.exito, 'Va mejorando')
            : (CupertinoIcons.arrow_right, c.acento, 'Se mantiene estable');

    final cambio = dif == 0
        ? 'Quedó igual que'
        : dif > 0
            ? 'Subió $dif ${dif == 1 ? 'punto' : 'puntos'} desde'
            : 'Bajó ${-dif} ${dif == -1 ? 'punto' : 'puntos'} desde';
    final detalle = '$cambio el análisis del ${_diaMes(previo.fecha)} '
        '(${previo.valor.round()} → ${ultimo.valor.round()}).';
    final desdeInicio = puntos.length >= 3
        ? ' En ${puntos.length} análisis pasó de ${puntos.first.valor.round()} a ${ultimo.valor.round()}.'
        : '';

    return Row(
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
                      fontSize: 16,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 2),
              Text(detalle + desdeInicio,
                  style: TextStyle(
                      color: c.textoSecundario, fontSize: 13.5, height: 1.35)),
            ],
          ),
        ),
      ],
    );
  }
}

class _SoloUno extends StatelessWidget {
  final _Punto punto;
  const _SoloUno({required this.punto});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final color =
        ColoresSemaforo.deValor(punto.valor, punto.temprana, punto.avanzada);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.18),
            shape: BoxShape.circle,
          ),
          child: Text('${punto.valor.round()}',
              style: TextStyle(
                  color: c.texto, fontSize: 16, fontWeight: FontWeight.w700)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            'Tiene un solo análisis (nivel de daño ${punto.valor.round()} el ${_diaMes(punto.fecha)}). '
            'Vuelve a analizarlo en unos días y aquí verás si va empeorando.',
            style: TextStyle(
                color: c.textoSecundario, fontSize: 13.5, height: 1.4),
          ),
        ),
      ],
    );
  }
}

class _Grafica extends StatelessWidget {
  final List<_Punto> puntos;
  final void Function(_Punto) alTocar;
  const _Grafica({required this.puntos, required this.alTocar});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final temprana = puntos.last.temprana;
    final avanzada = puntos.last.avanzada;
    final n = puntos.length;
    final cada = math.max(1, (n / 5).ceil());

    Color colorDe(_Punto p) =>
        ColoresSemaforo.deValor(p.valor, p.temprana, p.avanzada);

    return SizedBox(
      height: 190,
      child: LineChart(
        LineChartData(
          minX: -0.35,
          maxX: n - 1 + 0.35,
          minY: 0,
          maxY: 100,
          clipData: const FlClipData.all(),
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: false),
          rangeAnnotations: RangeAnnotations(
            horizontalRangeAnnotations: [
              HorizontalRangeAnnotation(
                  y1: 0,
                  y2: temprana,
                  color: ColoresSemaforo.verde.withValues(alpha: 0.13)),
              HorizontalRangeAnnotation(
                  y1: temprana,
                  y2: avanzada,
                  color: ColoresSemaforo.amarillo.withValues(alpha: 0.16)),
              HorizontalRangeAnnotation(
                  y1: avanzada,
                  y2: 100,
                  color: ColoresSemaforo.rojo.withValues(alpha: 0.13)),
            ],
          ),
          titlesData: FlTitlesData(
            topTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            rightTitles:
                const AxisTitles(sideTitles: SideTitles(showTitles: false)),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: 50,
                getTitlesWidget: (v, meta) => Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text('${v.round()}',
                      textAlign: TextAlign.right,
                      style:
                          TextStyle(color: c.textoTerciario, fontSize: 11)),
                ),
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 24,
                interval: 1,
                getTitlesWidget: (v, meta) {
                  final i = v.round();
                  if ((v - i).abs() > 0.01 || i < 0 || i >= n) {
                    return const SizedBox.shrink();
                  }
                  final mostrar = i == n - 1 || ((n - 1 - i) % cada == 0);
                  if (!mostrar) return const SizedBox.shrink();
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(_diaMes(puntos[i].fecha),
                        style:
                            TextStyle(color: c.textoTerciario, fontSize: 11)),
                  );
                },
              ),
            ),
          ),
          lineTouchData: LineTouchData(
            handleBuiltInTouches: true,
            touchCallback: (evento, respuesta) {
              if (evento is! FlTapUpEvent) return;
              final spots = respuesta?.lineBarSpots;
              if (spots == null || spots.isEmpty) return;
              final i = spots.first.x.round();
              if (i >= 0 && i < n) alTocar(puntos[i]);
            },
            touchTooltipData: LineTouchTooltipData(
              getTooltipColor: (_) =>
                  c.esOscuro ? const Color(0xFF3A3A3C) : const Color(0xFF2C2C2E),
              tooltipRoundedRadius: 10,
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItems: (spots) => [
                for (final s in spots)
                  LineTooltipItem(
                    '${s.y.round()} / 100\n',
                    const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 13),
                    children: [
                      TextSpan(
                        text: _diaMes(puntos[s.x.round()].fecha),
                        style: const TextStyle(
                            color: Color(0xFFD1D1D6),
                            fontWeight: FontWeight.w400,
                            fontSize: 12),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: [
                for (int i = 0; i < n; i++) FlSpot(i.toDouble(), puntos[i].valor),
              ],
              isCurved: true,
              curveSmoothness: 0.2,
              preventCurveOverShooting: true,
              color: c.texto.withValues(alpha: 0.75),
              barWidth: 2.5,
              dotData: FlDotData(
                show: true,
                getDotPainter: (spot, _, __, i) => FlDotCirclePainter(
                  radius: i == n - 1 ? 6.5 : 5,
                  color: colorDe(puntos[i]),
                  strokeWidth: 2,
                  strokeColor: c.superficie,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  final String texto;
  final bool elegido;
  final VoidCallback onTap;
  const _Chip({required this.texto, required this.elegido, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: elegido ? c.acento : c.superficieAlta,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          texto,
          style: TextStyle(
            color: elegido ? Colors.white : c.texto,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
