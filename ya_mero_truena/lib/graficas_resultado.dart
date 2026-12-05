import 'dart:math' as math;

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';

import 'tema/tema.dart';

class ColoresSemaforo {
  static const verde = Color(0xFF34C759);
  static const amarillo = Color(0xFFFFCC00);
  static const rojo = Color(0xFFFF3B30);

  static Color deValor(double v, double temprana, double avanzada) =>
      v >= avanzada ? rojo : (v >= temprana ? amarillo : verde);
}

int? luzDeEstado(String? estado) => switch (estado) {
  'sano' => 0,
  'falla_temprana' || 'indeterminado' => 1,
  'falla_avanzada' => 2,
  _ => null,
};

String textoDeLuz(int? luz, String? estado) => switch (luz) {
  0 => 'Verde · sin daño',
  1 =>
    estado == 'indeterminado'
        ? 'Amarillo · resultado dudoso, vuelve a grabar'
        : 'Amarillo · daño inicial, revísalo pronto',
  2 => 'Rojo · daño avanzado, atiéndelo ya',
  _ => 'Sin semáforo: no se pudo evaluar el ventilador',
};

typedef DatosDano = ({
  double valor,
  double temprana,
  double avanzada,
  Map<String, double> porFalla,
});

DatosDano? danoDeAnalisis(Map<String, dynamic>? datosAnalisis) {
  final diag = datosAnalisis?['diagnostico'];
  if (diag is! Map) return null;
  final g = diag['graficas'];
  final d = g is Map ? g['dano'] : null;
  final mRaw = diag['metricas'] ?? datosAnalisis?['metricas'];
  final m = mRaw is Map ? mRaw : const {};
  double? n(dynamic v) => v is num ? v.toDouble() : null;
  final porFallaRaw = d is Map ? d['porFalla'] : m['scores'];
  if (porFallaRaw is! Map) return null;
  final porFalla = <String, double>{
    for (final e in porFallaRaw.entries)
      if (e.value is num) '${e.key}': (e.value as num).toDouble(),
  };
  final valor = n(d is Map ? d['valor'] : m['maxScore']) ??
      (porFalla.isEmpty
          ? null
          : porFalla.values.reduce((a, b) => a > b ? a : b));
  if (valor == null) return null;
  return (
    valor: valor,
    temprana: n(d is Map ? d['temprana'] : null) ?? 42,
    avanzada: n(d is Map ? d['avanzada'] : null) ?? 70,
    porFalla: porFalla,
  );
}

class Semaforo extends StatelessWidget {
  final int? luz;
  const Semaforo({super.key, required this.luz});

  @override
  Widget build(BuildContext context) {
    const colores = [
      ColoresSemaforo.verde,
      ColoresSemaforo.amarillo,
      ColoresSemaforo.rojo,
    ];
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF1C1C1E),
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: const Color(0xFF3A3A3C), width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (int i = 0; i < 3; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            _Foco(color: colores[i], encendido: luz == i),
          ],
        ],
      ),
    );
  }
}

class _Foco extends StatelessWidget {
  final Color color;
  final bool encendido;
  const _Foco({required this.color, required this.encendido});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 400),
      curve: Curves.easeOut,
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: encendido ? color : color.withValues(alpha: 0.16),
        boxShadow: encendido
            ? [
                BoxShadow(
                  color: color.withValues(alpha: 0.65),
                  blurRadius: 18,
                  spreadRadius: 1,
                ),
              ]
            : null,
      ),
    );
  }
}

class GraficaNivelDano extends StatelessWidget {
  final double valor;
  final double temprana;
  final double avanzada;
  const GraficaNivelDano({
    super.key,
    required this.valor,
    required this.temprana,
    required this.avanzada,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final v = valor.clamp(0, 100).toDouble();
    final color = ColoresSemaforo.deValor(v, temprana, avanzada);
    const alto = 12.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              '${v.round()}',
              style: TextStyle(
                color: c.texto,
                fontSize: 34,
                fontWeight: FontWeight.w700,
                height: 1,
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 3),
              child: Text(
                '/ 100',
                style: TextStyle(color: c.textoSecundario, fontSize: 15),
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                v >= avanzada
                    ? 'Avanzado'
                    : (v >= temprana ? 'Inicial' : 'Sin daño'),
                style: TextStyle(
                  color: c.texto,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        LayoutBuilder(
          builder: (context, cons) {
            final w = cons.maxWidth;
            double x(double p) => w * p / 100;
            return SizedBox(
              height: alto + 22,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: alto,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(alto / 2),
                      child: Row(
                        children: [
                          Expanded(
                            flex: (temprana * 10).round(),
                            child: Container(
                              color: ColoresSemaforo.verde.withValues(
                                alpha: 0.85,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            flex: ((avanzada - temprana) * 10).round(),
                            child: Container(
                              color: ColoresSemaforo.amarillo.withValues(
                                alpha: 0.9,
                              ),
                            ),
                          ),
                          const SizedBox(width: 2),
                          Expanded(
                            flex: ((100 - avanzada) * 10).round(),
                            child: Container(
                              color: ColoresSemaforo.rojo.withValues(
                                alpha: 0.85,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Positioned(
                    top: -5,
                    left: (x(v) - 11).clamp(-4.0, w - 18),
                    child: Container(
                      width: 22,
                      height: alto + 10,
                      decoration: BoxDecoration(
                        color: c.superficie,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: c.texto, width: 2.5),
                      ),
                    ),
                  ),
                  for (final (p, t) in [
                    (0.0, '0'),
                    (temprana, '${temprana.round()}'),
                    (avanzada, '${avanzada.round()}'),
                    (100.0, '100'),
                  ])
                    Positioned(
                      top: alto + 6,
                      left: (x(p) - 14).clamp(0.0, w - 28),
                      width: 28,
                      child: Text(
                        t,
                        textAlign: p == 0
                            ? TextAlign.left
                            : (p == 100 ? TextAlign.right : TextAlign.center),
                        style: TextStyle(
                          color: c.textoTerciario,
                          fontSize: 11.5,
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 14,
          runSpacing: 4,
          children: [
            _Leyenda(color: ColoresSemaforo.verde, texto: 'Sano'),
            _Leyenda(color: ColoresSemaforo.amarillo, texto: 'Falla temprana'),
            _Leyenda(color: ColoresSemaforo.rojo, texto: 'Falla avanzada'),
          ],
        ),
      ],
    );
  }
}

class _Leyenda extends StatelessWidget {
  final Color color;
  final String texto;
  const _Leyenda({required this.color, required this.texto});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(texto, style: TextStyle(color: c.textoSecundario, fontSize: 12)),
      ],
    );
  }
}

class GraficaFallas extends StatelessWidget {
  final Map<String, double> porFalla;
  final double temprana;
  final double avanzada;
  const GraficaFallas({
    super.key,
    required this.porFalla,
    required this.temprana,
    required this.avanzada,
  });

  static const _nombres = {
    'rodamiento': 'Rodamiento',
    'desbalanceo': 'Desbalanceo',
    'holgura': 'Holgura',
    'desgaste': 'Desgaste',
  };

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final tipos = _nombres.keys.toList();
    final linea = c.textoTerciario.withValues(alpha: 0.6);

    return SizedBox(
      height: 200,
      child: BarChart(
        BarChartData(
          minY: 0,
          maxY: 100,
          alignment: BarChartAlignment.spaceAround,
          barTouchData: BarTouchData(enabled: false),
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              HorizontalLine(
                y: temprana,
                color: linea,
                strokeWidth: 1,
                dashArray: [4, 4],
              ),
              HorizontalLine(
                y: avanzada,
                color: linea,
                strokeWidth: 1,
                dashArray: [4, 4],
              ),
            ],
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 28,
                interval: 1,
                getTitlesWidget: (v, meta) {
                  final marcas = {0.0, temprana, avanzada, 100.0};
                  if (!marcas.contains(v)) return const SizedBox.shrink();
                  return Text(
                    '${v.round()}',
                    style: TextStyle(color: c.textoTerciario, fontSize: 11),
                  );
                },
              ),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 40,
                getTitlesWidget: (v, meta) {
                  final i = v.toInt();
                  if (i < 0 || i >= tipos.length) {
                    return const SizedBox.shrink();
                  }
                  final p = porFalla[tipos[i]] ?? 0;
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      children: [
                        Text(
                          _nombres[tipos[i]]!,
                          style: TextStyle(
                            color: c.textoSecundario,
                            fontSize: 11.5,
                          ),
                        ),
                        Text(
                          '${p.round()}',
                          style: TextStyle(
                            color: c.texto,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          barGroups: [
            for (int i = 0; i < tipos.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: math.max(
                      1.5,
                      (porFalla[tipos[i]] ?? 0).clamp(0, 100).toDouble(),
                    ),
                    width: 26,
                    color: ColoresSemaforo.deValor(
                      porFalla[tipos[i]] ?? 0,
                      temprana,
                      avanzada,
                    ),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(6),
                    ),
                    backDrawRodData: BackgroundBarChartRodData(
                      show: true,
                      toY: 100,
                      color: c.textoTerciario.withValues(alpha: 0.1),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}

class GraficaEspectro extends StatelessWidget {
  final List<double> hz;
  final List<double> db;
  final double? aspasHz;
  final double? chirridoHz;
  const GraficaEspectro({
    super.key,
    required this.hz,
    required this.db,
    this.aspasHz,
    this.chirridoHz,
  });

  static double _lg(double v) => math.log(v) / math.ln10;

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final minX = _lg(hz.first);
    final maxX = _lg(hz.last);
    final spots = [
      for (int i = 0; i < hz.length && i < db.length; i++)
        FlSpot(_lg(hz[i]), db[i]),
    ];
    const etiquetas = {
      50: '50',
      100: '100',
      200: '200',
      500: '500',
      1000: '1k',
      2000: '2k',
      5000: '5k',
    };

    VerticalLine marca(double f, String texto, Color color) => VerticalLine(
      x: _lg(f),
      color: color,
      strokeWidth: 1.5,
      dashArray: [3, 3],
      label: VerticalLineLabel(
        show: true,
        alignment: Alignment.topRight,
        padding: const EdgeInsets.only(left: 4, top: 2),
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
        labelResolver: (_) => texto,
      ),
    );

    return SizedBox(
      height: 190,
      child: LineChart(
        LineChartData(
          minX: minX,
          maxX: maxX,
          minY: -70,
          maxY: 0,
          lineTouchData: const LineTouchData(enabled: false),
          borderData: FlBorderData(show: false),
          gridData: FlGridData(
            show: true,
            drawVerticalLine: false,
            horizontalInterval: 20,
            getDrawingHorizontalLine: (_) =>
                FlLine(color: c.separador, strokeWidth: 0.5),
          ),
          rangeAnnotations: RangeAnnotations(
            verticalRangeAnnotations: [
              if (hz.first < 60)
                VerticalRangeAnnotation(
                  x1: minX,
                  x2: _lg(60),
                  color: c.textoTerciario.withValues(alpha: 0.12),
                ),
            ],
          ),
          extraLinesData: ExtraLinesData(
            verticalLines: [
              if (aspasHz != null && aspasHz! > hz.first && aspasHz! < hz.last)
                marca(aspasHz!, 'Aspas', c.acento),
              if (chirridoHz != null &&
                  chirridoHz! > hz.first &&
                  chirridoHz! < hz.last)
                marca(chirridoHz!, 'Chirrido', ColoresSemaforo.rojo),
            ],
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: 0.05,
                getTitlesWidget: (v, meta) {
                  for (final e in etiquetas.entries) {
                    if ((v - _lg(e.key.toDouble())).abs() < 0.025) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          e.value,
                          style: TextStyle(
                            color: c.textoTerciario,
                            fontSize: 11,
                          ),
                        ),
                      );
                    }
                  }
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: spots,
              isCurved: true,
              curveSmoothness: 0.15,
              color: c.acento,
              barWidth: 2,
              dotData: const FlDotData(show: false),
              belowBarData: BarAreaData(
                show: true,
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    c.acento.withValues(alpha: 0.35),
                    c.acento.withValues(alpha: 0.02),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class GraficaTiempo extends StatelessWidget {
  final double pasoS;
  final List<double> rmsDb;
  final List<double> picoDb;
  const GraficaTiempo({
    super.key,
    required this.pasoS,
    required this.rmsDb,
    required this.picoDb,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final dur = rmsDb.length * pasoS;
    final intervalo = dur <= 8 ? 1.0 : (dur <= 16 ? 2.0 : 5.0);
    List<FlSpot> puntos(List<double> v) => [
      for (int i = 0; i < v.length; i++)
        FlSpot((i + 0.5) * pasoS, v[i].clamp(-20, 25).toDouble()),
    ];

    return SizedBox(
      height: 170,
      child: LineChart(
        LineChartData(
          minX: 0,
          maxX: dur,
          minY: -20,
          maxY: 25,
          lineTouchData: const LineTouchData(enabled: false),
          borderData: FlBorderData(show: false),
          gridData: const FlGridData(show: false),
          extraLinesData: ExtraLinesData(
            horizontalLines: [
              HorizontalLine(y: 0, color: c.separador, strokeWidth: 1),
            ],
          ),
          titlesData: FlTitlesData(
            topTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            rightTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            leftTitles: const AxisTitles(
              sideTitles: SideTitles(showTitles: false),
            ),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: 22,
                interval: intervalo,
                getTitlesWidget: (v, meta) {
                  if (v > dur - intervalo * 0.4 && v != 0) {
                    return const SizedBox.shrink();
                  }
                  return Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '${v.round()} s',
                      style: TextStyle(color: c.textoTerciario, fontSize: 11),
                    ),
                  );
                },
              ),
            ),
          ),
          lineBarsData: [
            LineChartBarData(
              spots: puntos(picoDb),
              color: c.textoTerciario.withValues(alpha: 0.7),
              barWidth: 1,
              dotData: const FlDotData(show: false),
            ),
            LineChartBarData(
              spots: puntos(rmsDb),
              isCurved: true,
              curveSmoothness: 0.2,
              color: c.acento,
              barWidth: 2.2,
              dotData: const FlDotData(show: false),
            ),
          ],
        ),
      ),
    );
  }
}
