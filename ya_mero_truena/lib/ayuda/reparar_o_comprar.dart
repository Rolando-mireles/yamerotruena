import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../tema/componentes.dart';
import '../tema/tema.dart';
import 'buscar_ayuda.dart';

typedef Rango = ({int min, int max});

class OpcionCosto {
  final String quien;
  final String que;
  final Rango precio;
  const OpcionCosto(this.quien, this.que, this.precio);
}

enum Veredicto { reparar, depende, comprar }

class EstimacionCosto {
  final Veredicto veredicto;
  final String titulo;
  final String razon;
  final OpcionCosto? tuMismo;
  final OpcionCosto tecnico;
  final OpcionCosto nuevo;
  final TipoAyuda ayuda;
  const EstimacionCosto({
    required this.veredicto,
    required this.titulo,
    required this.razon,
    required this.tuMismo,
    required this.tecnico,
    required this.nuevo,
    required this.ayuda,
  });
}

const _nuevoPorTipo = <String, Rango>{
  'techo': (min: 1100, max: 2800),
  'pedestal': (min: 600, max: 1500),
  'torre': (min: 900, max: 2200),
  'pared': (min: 650, max: 1500),
  'mesa': (min: 350, max: 900),
};

const _nombreTipo = <String, String>{
  'techo': 'de techo',
  'pedestal': 'de pedestal',
  'torre': 'de torre',
  'pared': 'de pared',
  'mesa': 'de mesa',
};

int _vidaUtil(String? tipo) => tipo == 'techo' ? 15 : 10;

int _medio(Rango r) => (r.min + r.max) ~/ 2;

String pesos(int v) {
  final s = v.toString();
  final b = StringBuffer();
  for (int i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
    b.write(s[i]);
  }
  return '\$$b';
}

String rangoTexto(Rango r) => '${pesos(r.min)} – ${pesos(r.max)}';

String? _claveFalla(String? falla) {
  final f = (falla ?? '').toLowerCase();
  if (f.contains('rodamiento')) return 'rodamiento';
  if (f.contains('desbalance') || f.contains('aspa')) return 'desbalanceo';
  if (f.contains('holgura') || f.contains('suelta') || f.contains('floj')) {
    return 'holgura';
  }
  if (f.contains('desgaste') || f.contains('lubrica')) return 'desgaste';
  return null;
}

EstimacionCosto? estimarCosto({
  required String? estado,
  required String? fallaPrincipal,
  Map<String, dynamic>? contexto,
}) {
  if (estado != 'falla_temprana' && estado != 'falla_avanzada') return null;
  final avanzada = estado == 'falla_avanzada';
  final tipo = contexto?['tipo']?.toString();
  final techo = tipo == 'techo';
  final edad = (contexto?['edadAnios'] as num?)?.toInt();
  final sintomas = contexto?['sintomas'] is List
      ? (contexto!['sintomas'] as List).map((e) => '$e').toList()
      : <String>[];
  final motorDanado =
      sintomas.contains('olor') || sintomas.contains('se calienta');
  final capacitor = sintomas.contains('ruido al arrancar') ||
      sintomas.contains('pierde velocidad');
  final clave = _claveFalla(fallaPrincipal);

  final nuevoRango = _nuevoPorTipo[tipo] ?? _nuevoPorTipo['pedestal']!;
  final nuevo = OpcionCosto(
    'Ventilador nuevo',
    'Uno sencillo ${_nombreTipo[tipo] ?? 'de pedestal'}',
    nuevoRango,
  );

  OpcionCosto? tuMismo;
  OpcionCosto tecnico;
  if (motorDanado && avanzada) {
    tuMismo = null;
    tecnico = const OpcionCosto(
        'Con técnico', 'Rebobinar el motor', (min: 350, max: 800));
  } else {
    switch (clave) {
      case 'rodamiento':
      case 'desgaste':
        if (!avanzada) {
          tuMismo = const OpcionCosto('Hazlo tú',
              'Limpiar y lubricar (aceite ligero)', (min: 30, max: 60));
          tecnico = OpcionCosto('Con técnico', 'Mantenimiento completo',
              techo ? (min: 250, max: 450) : (min: 150, max: 300));
        } else {
          tuMismo = techo
              ? null
              : const OpcionCosto('Hazlo tú', 'Cambiar bujes o baleros (pieza)',
                  (min: 40, max: 120));
          tecnico = OpcionCosto('Con técnico', 'Cambio de rodamientos',
              techo ? (min: 300, max: 600) : (min: 200, max: 450));
        }
      case 'desbalanceo':
        tuMismo = avanzada
            ? OpcionCosto(
                'Hazlo tú',
                techo ? 'Kit de balanceo o aspas nuevas' : 'Aspas nuevas',
                techo ? (min: 60, max: 300) : (min: 80, max: 250))
            : const OpcionCosto(
                'Hazlo tú', 'Limpiar aspas y apretar tornillos', (min: 0, max: 50));
        tecnico = OpcionCosto('Con técnico', 'Revisar y balancear',
            techo ? (min: 200, max: 400) : (min: 150, max: 300));
      case 'holgura':
        tuMismo = const OpcionCosto(
            'Hazlo tú', 'Apretar tornillos (arandelas de presión)', (min: 0, max: 40));
        tecnico = const OpcionCosto(
            'Con técnico', 'Revisar y ajustar piezas', (min: 100, max: 250));
      default:
        tuMismo = null;
        tecnico = const OpcionCosto(
            'Con técnico', 'Revisión general', (min: 150, max: 300));
    }
  }
  if (capacitor && !(motorDanado && avanzada)) {
    tuMismo = OpcionCosto(
      'Hazlo tú',
      '${tuMismo?.que ?? 'Revisarlo'} + capacitor nuevo',
      (min: (tuMismo?.precio.min ?? 0) + 35, max: (tuMismo?.precio.max ?? 0) + 90),
    );
    tecnico = OpcionCosto(
      'Con técnico',
      '${tecnico.que} + capacitor',
      (min: tecnico.precio.min + 60, max: tecnico.precio.max + 120),
    );
  }

  final vida = _vidaUtil(tipo);
  final viejo = edad != null && edad >= vida;
  final ratioTecnico = _medio(tecnico.precio) / _medio(nuevoRango);
  final anios = edad == null ? '' : '$edad ${edad == 1 ? 'año' : 'años'}';
  final porciento = (ratioTecnico * 100 / 10).round() * 10;

  final Veredicto v;
  final String titulo;
  final String razon;
  if (motorDanado && avanzada && (viejo || ratioTecnico >= 0.45)) {
    v = Veredicto.comprar;
    titulo = 'Conviene comprar otro';
    razon = 'Rebobinar el motor cuesta casi lo mismo que uno nuevo'
        '${edad == null ? '' : ' (y ya tiene $anios)'}. '
        'Además, un motor que se calienta puede ser peligroso.';
  } else if (viejo && avanzada) {
    v = Veredicto.comprar;
    titulo = 'Considera comprar otro';
    razon = 'Tiene $anios: ya llegó a su vida útil (unos $vida años). '
        'Aunque lo repares, es probable que pronto falle otra pieza.';
  } else if (!avanzada) {
    v = Veredicto.reparar;
    titulo = 'Conviene repararlo';
    razon = tuMismo != null
        ? 'La falla apenas empieza: arreglarlo tú cuesta ${rangoTexto(tuMismo.precio)} y evita que empeore.'
        : 'La falla apenas empieza y repararlo cuesta mucho menos que uno nuevo.';
  } else if (ratioTecnico <= 0.35) {
    v = Veredicto.reparar;
    titulo = 'Conviene repararlo';
    razon = 'Aun con técnico cuesta bastante menos que uno nuevo'
        '${edad == null ? '' : ', y con $anios todavía le queda vida'}.';
  } else if (ratioTecnico >= 0.7 && tuMismo == null) {
    v = Veredicto.comprar;
    titulo = 'Considera comprar otro';
    razon = 'Con técnico cuesta cerca del $porciento% de uno nuevo. '
        'Pide presupuesto: si te cobran más, mejor compra otro.';
  } else {
    v = Veredicto.depende;
    titulo = 'Depende de quién lo arregle';
    razon = tuMismo != null
        ? 'Si lo arreglas tú, conviene. Con técnico cuesta cerca del $porciento% de uno nuevo.'
        : 'Con técnico cuesta cerca del $porciento% de uno nuevo. Pide presupuesto y compara.';
  }

  return EstimacionCosto(
    veredicto: v,
    titulo: titulo,
    razon: razon,
    tuMismo: tuMismo,
    tecnico: tecnico,
    nuevo: nuevo,
    ayuda: ayudaRecomendada(falla: fallaPrincipal, sintomas: sintomas),
  );
}

class TarjetaRepararOComprar extends StatelessWidget {
  final EstimacionCosto estimacion;
  const TarjetaRepararOComprar({super.key, required this.estimacion});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final e = estimacion;
    final (IconData icono, Color color) = switch (e.veredicto) {
      Veredicto.reparar => (CupertinoIcons.wrench_fill, c.exito),
      Veredicto.depende => (CupertinoIcons.arrow_right_arrow_left, c.advertencia),
      Veredicto.comprar => (CupertinoIcons.cart_fill, c.acento),
    };
    final maximo = e.nuevo.precio.max.toDouble();

    Widget fila(OpcionCosto o, Color colorBarra) => Padding(
          padding: const EdgeInsets.only(top: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(o.quien,
                            style: TextStyle(
                                color: c.texto,
                                fontSize: 15,
                                fontWeight: FontWeight.w600)),
                        Text(o.que,
                            style: TextStyle(
                                color: c.textoSecundario, fontSize: 13)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(rangoTexto(o.precio),
                      style: TextStyle(
                          color: c.texto,
                          fontSize: 15,
                          fontWeight: FontWeight.w700)),
                ],
              ),
              const SizedBox(height: 7),
              LayoutBuilder(builder: (context, caja) {
                final w = caja.maxWidth;
                final largo =
                    ((o.precio.max / maximo).clamp(0.0, 1.0) * w).clamp(8.0, w);
                return Container(
                  height: 8,
                  decoration: BoxDecoration(
                    color: c.superficieAlta,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  alignment: Alignment.centerLeft,
                  child: Container(
                    width: largo,
                    decoration: BoxDecoration(
                      color: colorBarra,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                );
              }),
            ],
          ),
        );

    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IconoCuadro(icono: icono, color: color, tamano: 34),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(e.titulo,
                        style: TextStyle(
                            color: c.texto,
                            fontSize: 17,
                            fontWeight: FontWeight.w700)),
                    const SizedBox(height: 2),
                    Text(e.razon,
                        style: TextStyle(
                            color: c.textoSecundario,
                            fontSize: 13.5,
                            height: 1.35)),
                  ],
                ),
              ),
            ],
          ),
          if (e.tuMismo != null) fila(e.tuMismo!, c.exito),
          fila(e.tecnico, c.advertencia),
          fila(e.nuevo, c.acento),
          const SizedBox(height: 12),
          Text(
            'Precios aproximados en México. Cambian según tu ciudad, la marca y el taller: pide presupuesto antes.',
            style: TextStyle(
                color: c.textoTerciario, fontSize: 12, height: 1.35),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () =>
                  mostrarBuscarAyuda(context, recomendada: e.ayuda),
              icon: const Icon(CupertinoIcons.map_pin_ellipse, size: 19),
              label: const Text('Buscar ayuda cerca'),
            ),
          ),
        ],
      ),
    );
  }
}
