import 'package:flutter/cupertino.dart';

import 'ayuda/buscar_ayuda.dart';
import 'ayuda/conoce_tu_ventilador.dart';
import 'modelo_contexto.dart';
import 'tema/componentes.dart';
import 'tema/tema.dart';

class _GuiaFalla {
  final String clave;
  final String nombre;
  final IconData icono;
  final Color color;
  final String sintomas;
  final List<String> pasos;
  const _GuiaFalla(this.clave, this.nombre, this.icono, this.color,
      this.sintomas, this.pasos);
}

const _guias = <_GuiaFalla>[
  _GuiaFalla(
    'rodamiento',
    'Rodamientos',
    CupertinoIcons.gear_alt_fill,
    Color(0xFFFF3B30),
    'Zumbido o chirrido que sube con la velocidad; golpeteo rítmico.',
    [
      'Desconecta el ventilador y gira el eje con la mano: debe girar suave y sin juego.',
      'Lubrica los rodamientos con el aceite que indica el fabricante (unas gotas bastan).',
      'Si el ruido sigue después de lubricar, reemplaza el rodamiento.',
      'Mientras tanto, evita usarlo en velocidad alta o sin supervisión.',
    ],
  ),
  _GuiaFalla(
    'desbalance',
    'Desbalanceo de aspas',
    CupertinoIcons.wind,
    Color(0xFFFF9500),
    'Vibración, bamboleo o un “wom-wom” grave que acompaña cada vuelta.',
    [
      'Limpia las aspas: el polvo acumulado pesa distinto en cada una.',
      'Aprieta los tornillos de las aspas y del soporte.',
      'Revisa que ninguna aspa esté doblada, rota o fuera de nivel.',
      'En ventiladores de techo usa un kit de balanceo con contrapesos.',
    ],
  ),
  _GuiaFalla(
    'holgura',
    'Piezas flojas',
    CupertinoIcons.wrench_fill,
    Color(0xFF5856D6),
    'Traqueteo o “clac” metálico irregular, sobre todo al arrancar.',
    [
      'Revisa tornillos de la rejilla, la base y la carcasa del motor.',
      'Coloca arandelas de presión donde los tornillos se aflojen seguido.',
      'Verifica que la rejilla no roce con las aspas.',
    ],
  ),
  _GuiaFalla(
    'motor',
    'Motor',
    CupertinoIcons.bolt_fill,
    Color(0xFFAF52DE),
    'Se calienta, huele a quemado o hace un zumbido eléctrico.',
    [
      'Apágalo y desconéctalo si huele a quemado.',
      'Limpia las ranuras de ventilación del motor para que no se sobrecaliente.',
      'Si el motor está muy caliente tras poco uso, pide una revisión técnica.',
    ],
  ),
  _GuiaFalla(
    'capacitor',
    'Capacitor',
    CupertinoIcons.battery_25,
    Color(0xFF34C759),
    'No arranca solo, arranca lento o pierde fuerza en velocidad alta.',
    [
      'Si necesita un empujón para arrancar, el capacitor suele estar agotado.',
      'Es una pieza barata; cámbiala con el ventilador desconectado o con un técnico.',
    ],
  ),
  _GuiaFalla(
    'desgaste',
    'Desgaste general',
    CupertinoIcons.hourglass,
    Color(0xFF8E8E93),
    'Ruido que aumenta poco a poco con los meses.',
    [
      'Reduce las horas continuas de uso y deja que descanse.',
      'Programa una limpieza y lubricación completa.',
      'Analízalo cada mes para ver si el desgaste avanza.',
    ],
  ),
];

const _rutina = [
  (CupertinoIcons.sparkles, 'Cada mes', 'Limpia aspas y rejillas con un paño húmedo, siempre desconectado.'),
  (CupertinoIcons.drop_fill, 'Cada 6 meses', 'Lubrica rodamientos y revisa tornillos. Alarga su vida y reduce el consumo.'),
  (CupertinoIcons.timer, 'Uso diario', 'Evita la velocidad máxima durante muchas horas seguidas.'),
  (CupertinoIcons.exclamationmark_shield_fill, 'Señales de alerta', 'Vibración, olor a quemado o calentamiento: apágalo antes de seguir.'),
];

class ConsejosScreen extends StatelessWidget {
  final Map<String, dynamic>? datosAnalisis;
  final Map<String, dynamic>? contexto;
  final ContextoVentilador? contextoVentilador;
  final bool esPestana;

  const ConsejosScreen({
    super.key,
    this.datosAnalisis,
    this.contexto,
    this.contextoVentilador,
    this.esPestana = false,
  });

  Map<String, dynamic> get _diag {
    final d = datosAnalisis?['diagnostico'];
    return d is Map ? Map<String, dynamic>.from(d) : {};
  }

  String get _fallaPrincipal {
    final raw = _diag['posiblesFallas'];
    if (raw is! List || raw.isEmpty) return '';
    final lista = raw.whereType<Map>().toList()
      ..sort((a, b) => ((b['probabilidad'] as num?) ?? 0)
          .compareTo((a['probabilidad'] as num?) ?? 0));
    return lista.first['falla']?.toString() ?? '';
  }

  _GuiaFalla? _guiaPara(String falla) {
    final f = falla.toLowerCase();
    for (final g in _guias) {
      if (f.contains(g.clave)) return g;
    }
    if (f.contains('aspa') || f.contains('desalinea')) return _guias[1];
    if (f.contains('suciedad') || f.contains('polvo')) return _guias[1];
    if (f.contains('floj')) return _guias[2];
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final hayDiag = _diag.isNotEmpty;
    final estado = _diag['estado']?.toString();
    final falla = _fallaPrincipal;
    final guia = hayDiag && EstadoVisual.esFalla(estado) ? _guiaPara(falla) : null;
    final ctx = contextoVentilador?.toJson() ?? contexto;

    return PaginaIOS(
      titulo: esPestana ? 'Consejos' : 'Cómo repararlo',
      esPestana: esPestana,
      tituloAnterior: esPestana ? null : 'Resultado',
      hijos: [
        if (hayDiag) ...[
          _tarjetaDiagnostico(context, c, estado, falla, guia),
          if (ctx != null) _tuVentilador(c, ctx),
          const SizedBox(height: 8),
        ],
        GrupoLista(
          sangriaSeparador: 58,
          hijos: [
            FilaLista(
              icono: CupertinoIcons.square_grid_2x2_fill,
              colorIcono: const Color(0xFF5856D6),
              titulo: 'Conoce tu ventilador',
              subtitulo: 'Sus piezas, qué hacen y cómo suenan cuando fallan.',
              onTap: () => Navigator.push(
                context,
                CupertinoPageRoute(
                  builder: (_) => ConoceTuVentiladorScreen(
                    parteInicial: guia == null ? null : parteDeFalla(falla),
                    tituloAnterior: esPestana ? 'Consejos' : 'Cómo repararlo',
                  ),
                ),
              ),
            ),
            FilaLista(
              icono: CupertinoIcons.map_pin_ellipse,
              colorIcono: const Color(0xFF34C759),
              titulo: 'Buscar ayuda cerca',
              subtitulo: 'Talleres, especialistas en motores y refacciones.',
              onTap: () => mostrarBuscarAyuda(
                context,
                recomendada: ayudaRecomendada(
                  falla: hayDiag ? falla : null,
                  sintomas: ctx?['sintomas'] is List
                      ? (ctx!['sintomas'] as List).map((e) => '$e').toList()
                      : const [],
                ),
              ),
            ),
          ],
        ),
        const TituloSeccion('Rutina de cuidado'),
        GrupoLista(
          sangriaSeparador: 58,
          hijos: [
            for (final r in _rutina)
              FilaLista(
                icono: r.$1,
                colorIcono: c.acento,
                titulo: r.$2,
                subtitulo: r.$3,
              ),
          ],
        ),
        const TituloSeccion('Guía por tipo de falla'),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 10),
          child: Text(
            'Toca una para ver los síntomas y qué hacer.',
            style: TextStyle(color: c.textoSecundario, fontSize: 14),
          ),
        ),
        Tarjeta(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (int i = 0; i < _guias.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 58),
                    child: Container(height: 0.5, color: c.separador),
                  ),
                _GuiaExpandible(
                  guia: _guias[i],
                  abierta: guia != null && guia.clave == _guias[i].clave,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
        Aviso(
          icono: CupertinoIcons.hand_raised_fill,
          color: c.peligro,
          titulo: 'Seguridad primero',
          texto:
              'Desconecta siempre el ventilador antes de tocar aspas, motor o cables. Si no te sientes seguro, acude con un técnico.',
        ),
      ],
    );
  }

  Widget _tarjetaDiagnostico(BuildContext context, AppColores c,
      String? estado, String falla, _GuiaFalla? guia) {
    final ev = EstadoVisual.de(context, estado);
    final sano = estado == 'sano';
    final recs = _diag['recomendaciones'] is List
        ? (_diag['recomendaciones'] as List).map((e) => '$e').toList()
        : <String>[];
    final pasos = guia?.pasos ?? recs;
    return Tarjeta(
      padding: const EdgeInsets.all(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconoCirculo(
                  icono: guia?.icono ?? ev.icono,
                  color: guia?.color ?? ev.color,
                  tamano: 48),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      sano ? 'Tu ventilador está bien' : 'Para la falla detectada',
                      style: TextStyle(color: c.textoSecundario, fontSize: 13.5),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      sano
                          ? 'Cuidados preventivos'
                          : (falla.isNotEmpty
                              ? falla
                              : _diag['titulo']?.toString() ?? ev.etiqueta),
                      style: TextStyle(
                        color: c.texto,
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (pasos.isNotEmpty) const SizedBox(height: 4),
          for (int i = 0; i < pasos.length; i++) _paso(c, i + 1, pasos[i]),
        ],
      ),
    );
  }

  Widget _paso(AppColores c, int n, String texto) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 24,
            height: 24,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.acentoSuave, shape: BoxShape.circle),
            child: Text('$n',
                style: TextStyle(
                    color: c.acento, fontSize: 12.5, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(texto,
                style: TextStyle(color: c.texto, fontSize: 15, height: 1.4)),
          ),
        ],
      ),
    );
  }

  Widget _tuVentilador(AppColores c, Map<String, dynamic> ctx) {
    String cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
    final sintomas = ctx['sintomas'] is List
        ? (ctx['sintomas'] as List)
            .map((s) => ContextoVentilador.etiquetaSintoma('$s'))
            .join(', ')
        : '';
    final filas = <(String, String)>[
      if (ctx['nombre'] != null) ('Nombre', '${ctx['nombre']}'),
      if (ctx['tipo'] != null) ('Tipo', cap('${ctx['tipo']}')),
      if (ctx['edadAnios'] != null) ('Antigüedad', '${ctx['edadAnios']} años'),
      if (ctx['velocidad'] != null) ('Velocidad al grabar', cap('${ctx['velocidad']}')),
      if (sintomas.isNotEmpty) ('Síntomas', sintomas),
      if (ctx['ruidoDesde'] != null)
        ('Ruido desde', ContextoVentilador.etiquetaRuidoDesde('${ctx['ruidoDesde']}')),
    ];
    if (filas.isEmpty) return const SizedBox.shrink();
    return GrupoLista(
      titulo: 'Tu ventilador',
      sangriaSeparador: 16,
      hijos: [
        for (final f in filas) FilaLista(titulo: f.$1, valor: f.$2),
      ],
    );
  }
}

class _GuiaExpandible extends StatefulWidget {
  final _GuiaFalla guia;
  final bool abierta;
  const _GuiaExpandible({required this.guia, this.abierta = false});

  @override
  State<_GuiaExpandible> createState() => _GuiaExpandibleState();
}

class _GuiaExpandibleState extends State<_GuiaExpandible> {
  late bool _abierta = widget.abierta;

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final g = widget.guia;
    return Column(
      children: [
        FilaLista(
          icono: g.icono,
          colorIcono: g.color,
          titulo: g.nombre,
          onTap: () => setState(() => _abierta = !_abierta),
          trailing: AnimatedRotation(
            turns: _abierta ? 0.25 : 0,
            duration: const Duration(milliseconds: 180),
            child: Icon(CupertinoIcons.chevron_forward,
                size: 17, color: c.textoTerciario),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: !_abierta
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.fromLTRB(58, 0, 16, 16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Cómo se escucha',
                          style: TextStyle(
                              color: c.textoSecundario,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600)),
                      const SizedBox(height: 3),
                      Text(g.sintomas,
                          style: TextStyle(color: c.texto, fontSize: 14.5, height: 1.4)),
                      const SizedBox(height: 10),
                      Text('Qué hacer',
                          style: TextStyle(
                              color: c.textoSecundario,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600)),
                      for (final p in g.pasos)
                        Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Padding(
                                padding: const EdgeInsets.only(top: 7, right: 8),
                                child: Container(
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(
                                      color: g.color, shape: BoxShape.circle),
                                ),
                              ),
                              Expanded(
                                child: Text(p,
                                    style: TextStyle(
                                        color: c.texto, fontSize: 14.5, height: 1.4)),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
