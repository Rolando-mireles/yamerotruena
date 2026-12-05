import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'ayuda/buscar_ayuda.dart';
import 'ayuda/conoce_tu_ventilador.dart';
import 'ayuda/reparar_o_comprar.dart';
import 'compartir_resultado.dart';
import 'consejos.dart';
import 'escuchar_ruido.dart';
import 'graficas_resultado.dart';
import 'modelo_contexto.dart';
import 'servicio_historial.dart';
import 'tema/componentes.dart';
import 'tema/tema.dart';

class ResultadoAnalisisScreen extends StatefulWidget {
  final Map<String, dynamic>? datosAnalisis;

  final Map<String, dynamic>? contexto;

  final ContextoVentilador? contextoVentilador;

  final Map<String, dynamic>? analisisPrevio;

  final bool grabacionEstandar;

  final String? fechaIsoRegistro;

  final bool desdeHistorial;

  final String tituloAnterior;

  const ResultadoAnalisisScreen({
    super.key,
    this.datosAnalisis,
    this.contexto,
    this.contextoVentilador,
    this.analisisPrevio,
    this.grabacionEstandar = false,
    this.fechaIsoRegistro,
    this.desdeHistorial = false,
    this.tituloAnterior = 'Inicio',
  });

  factory ResultadoAnalisisScreen.desdeRegistro(
    Map<String, dynamic> registro, {
    String tituloAnterior = 'Historial',
  }) {
    final datos = registro['datosAnalisis'] is Map
        ? Map<String, dynamic>.from(registro['datosAnalisis'] as Map)
        : <String, dynamic>{};
    final ctx = registro['contexto'] is Map
        ? Map<String, dynamic>.from(registro['contexto'] as Map)
        : null;
    return ResultadoAnalisisScreen(
      datosAnalisis: datos,
      contexto: ctx,
      fechaIsoRegistro: registro['fechaIso']?.toString(),
      desdeHistorial: true,
      tituloAnterior: tituloAnterior,
    );
  }

  @override
  State<ResultadoAnalisisScreen> createState() =>
      _ResultadoAnalisisScreenState();
}

class _Rec {
  final String texto;
  final String prioridad;
  final String plazo;
  final String? fallaRelacionada;
  final String? motivo;
  final String categoria;
  final String?
  accion;
  final List<String> pasos;

  _Rec({
    required this.texto,
    required this.prioridad,
    required this.plazo,
    this.fallaRelacionada,
    this.motivo,
    required this.categoria,
    this.accion,
    this.pasos = const [],
  });
}

class _ResultadoAnalisisScreenState extends State<ResultadoAnalisisScreen> {
  List<bool> _hechas = [];
  Map<String, dynamic>? _previo;
  bool _verTecnico = false;
  final Set<int> _pasosAbiertos = {};

  @override
  void initState() {
    super.initState();
    _previo = widget.analisisPrevio;
    _cargarRegistro();
  }

  Future<void> _cargarRegistro() async {
    final fecha = widget.fechaIsoRegistro;
    if (fecha == null) return;
    final lista = await ServicioHistorial.cargarHistorial();
    Map<String, dynamic>? reg;
    for (final r in lista) {
      if (r['fechaIso']?.toString() == fecha) {
        reg = r;
        break;
      }
    }
    if (reg == null || !mounted) return;
    final previo = widget.desdeHistorial
        ? await ServicioHistorial.analisisAnteriorA(reg)
        : _previo;
    if (!mounted) return;
    final h = reg['recomendacionesHechas'];
    setState(() {
      _hechas = h is List ? h.map((e) => e == true).toList() : [];
      _previo = previo;
    });
  }

  Map<String, dynamic> get _diag {
    final d = widget.datosAnalisis?['diagnostico'];
    if (d is Map) return Map<String, dynamic>.from(d);
    return {};
  }

  Map<String, dynamic> get _metricas {
    final m = _diag['metricas'] ?? widget.datosAnalisis?['metricas'];
    if (m is Map) return Map<String, dynamic>.from(m);
    return {};
  }

  Map<String, dynamic>? get _calidad {
    final c = _diag['calidadGrabacion'];
    if (c is Map) return Map<String, dynamic>.from(c);
    return null;
  }

  Map<String, dynamic>? get _ctx =>
      widget.contextoVentilador?.toJson() ?? widget.contexto;

  List<Map<String, dynamic>> get _fallas {
    final raw = _diag['posiblesFallas'];
    if (raw is! List) return [];
    final lista = raw
        .whereType<Map>()
        .map(
          (f) => {
            'falla': f['falla']?.toString() ?? 'Desconocida',
            'probabilidad': (f['probabilidad'] as num?)?.round() ?? 0,
          },
        )
        .where((f) => (f['probabilidad'] as int) > 0)
        .toList();
    lista.sort(
      (a, b) => (b['probabilidad'] as int).compareTo(a['probabilidad'] as int),
    );
    return lista;
  }

  int get _probPrincipal =>
      _fallas.isEmpty ? 0 : _fallas.first['probabilidad'] as int;

  Map<String, dynamic> get _graficas {
    final g = _diag['graficas'];
    return g is Map ? Map<String, dynamic>.from(g) : {};
  }

  static double? _num(dynamic v) => v is num ? v.toDouble() : null;

  static List<double>? _lista(dynamic v) =>
      v is List && v.isNotEmpty && v.every((e) => e is num)
      ? v.map((e) => (e as num).toDouble()).toList()
      : null;

  DatosDano? get _dano => danoDeAnalisis(widget.datosAnalisis);

  static const _ordenPrioridad = {'alta': 0, 'media': 1, 'baja': 2};
  static const _ordenPlazo = {
    'hoy': 0,
    'esta semana': 1,
    'este mes': 2,
    'proximo mantenimiento': 3,
  };

  static String _categoriaPorTexto(String texto) {
    final t = texto.toLowerCase();
    const claves = [
      'grab',
      'micrófono',
      'microfono',
      'distancia',
      'ruido de fondo',
      'ambiente',
      'segundos',
      'silencio',
      'volumen',
    ];
    return claves.any(t.contains) ? 'grabacion' : 'ventilador';
  }

  List<_Rec> get _recomendaciones => _recsDe(_diag);

  static List<_Rec> _recsDe(Map<String, dynamic> diag) {
    final estado = diag['estado']?.toString() ?? '';
    final lista = <_Rec>[];
    final raw = diag['recomendacionesDetalladas'];
    if (raw is List) {
      for (final r in raw.whereType<Map>()) {
        final texto = r['texto']?.toString() ?? r['accion']?.toString() ?? '';
        if (texto.isEmpty) continue;
        final p = r['prioridad']?.toString().toLowerCase() ?? '';
        final pl = r['plazo']?.toString().toLowerCase() ?? '';
        lista.add(
          _Rec(
            texto: texto,
            prioridad: _ordenPrioridad.containsKey(p) ? p : 'media',
            plazo: _ordenPlazo.containsKey(pl) ? pl : 'este mes',
            fallaRelacionada: r['fallaRelacionada']?.toString(),
            motivo: r['motivo']?.toString(),
            accion: r['accion']?.toString(),
            pasos: r['pasos'] is List
                ? (r['pasos'] as List)
                      .map((e) => e.toString())
                      .where((e) => e.isNotEmpty)
                      .toList()
                : const [],
            categoria: r['categoria']?.toString().toLowerCase() == 'grabacion'
                ? 'grabacion'
                : 'ventilador',
          ),
        );
      }
    }
    if (lista.isEmpty && diag['recomendaciones'] is List) {
      final prioridad = estado == 'falla_avanzada'
          ? 'alta'
          : estado == 'sano'
          ? 'baja'
          : 'media';
      for (final s in diag['recomendaciones'] as List) {
        final t = s.toString();
        if (t.isEmpty) continue;
        lista.add(
          _Rec(
            texto: t,
            prioridad: prioridad,
            plazo: prioridad == 'alta'
                ? 'hoy'
                : prioridad == 'media'
                ? 'esta semana'
                : 'este mes',
            categoria: _categoriaPorTexto(t),
          ),
        );
      }
    }
    lista.sort((a, b) {
      final p = (_ordenPrioridad[a.prioridad] ?? 1).compareTo(
        _ordenPrioridad[b.prioridad] ?? 1,
      );
      if (p != 0) return p;
      final s = (a.accion == 'desconectar' ? 0 : 1).compareTo(
        b.accion == 'desconectar' ? 0 : 1,
      );
      if (s != 0) return s;
      return (_ordenPlazo[a.plazo] ?? 2).compareTo(_ordenPlazo[b.plazo] ?? 2);
    });
    return lista;
  }

  Color _colorProb(AppColores c, int p) {
    final d = _dano;
    return ColoresSemaforo.deValor(
      p.toDouble(),
      d?.temprana ?? 42,
      d?.avanzada ?? 70,
    );
  }

  static String _etiquetaPlazo(String p) => switch (p) {
    'hoy' => 'Hoy',
    'esta semana' => 'Esta semana',
    'este mes' => 'Este mes',
    'proximo mantenimiento' => 'Próximo mantenimiento',
    _ => p,
  };

  static int _severidad(String estado) => switch (estado) {
    'sano' => 0,
    'falla_temprana' => 2,
    'falla_avanzada' => 3,
    _ => 1,
  };

  Future<void> _marcar(int i, bool v) async {
    setState(() {
      while (_hechas.length <= i) {
        _hechas.add(false);
      }
      _hechas[i] = v;
    });
    final f = widget.fechaIsoRegistro;
    if (f != null) {
      await ServicioHistorial.marcarRecomendacionHecha(
        fechaIso: f,
        indice: i,
        hecho: v,
      );
    }
  }

  Future<void> _eliminar() async {
    final f = widget.fechaIsoRegistro;
    if (f == null) return;
    final ok = await confirmar(
      context,
      titulo: '¿Eliminar este análisis?',
      mensaje: 'Se quitará de tu historial.',
      textoConfirmar: 'Eliminar',
      destructivo: true,
    );
    if (!ok) return;
    try {
      await ServicioHistorial.eliminarAnalisis(f);
      if (mounted) Navigator.pop(context);
    } catch (e) {
      if (mounted) mostrarMensaje(context, 'No se pudo eliminar: $e');
    }
  }

  void _compartir() => mostrarCompartirResultado(
        context,
        datosAnalisis: widget.datosAnalisis,
        contexto: _ctx,
        fechaIso: widget.fechaIsoRegistro,
      );

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final estado = _diag['estado']?.toString() ?? 'indeterminado';
    final ev = EstadoVisual.de(context, estado);
    final titulo = _diag['titulo']?.toString() ?? ev.etiqueta;
    final descripcion = _diag['descripcion']?.toString() ?? '';
    final confianza = (_diag['confianza'] as num?)?.round() ?? 0;
    final calidad = _calidad;
    final advertencias = <String>{
      ...((calidad?['advertencias'] as List?) ?? const []).map((e) => '$e'),
      ...((calidad?['motivos'] as List?) ?? const []).map((e) => '$e'),
    }.toList();
    final factorCalidad = (calidad?['factorCalidad'] as num?)?.toDouble();
    final fallas = _fallas;
    final recs = _recomendaciones;
    final orientativo = confianza < 60 || estado == 'indeterminado';
    final esSano = estado == 'sano';
    final ctx = _ctx;
    final nombre = ctx?['nombre']?.toString();
    final fecha = widget.fechaIsoRegistro;
    final luz = luzDeEstado(estado);
    final dano = luz != null ? _dano : null;
    final g = _graficas;
    final espectro = g['espectro'] is Map ? g['espectro'] as Map : null;
    final espHz = _lista(espectro?['hz']);
    final espDb = _lista(espectro?['db']);
    final nivel = g['nivel'] is Map ? g['nivel'] as Map : null;
    final nivRms = _lista(nivel?['rmsDb']);
    final nivPico = _lista(nivel?['picoDb']);
    final nivPaso = _num(nivel?['pasoS']);
    final hayEspectro = espHz != null && espDb != null && espHz.length > 5;
    final hayTiempo = nivRms != null && nivPaso != null && nivRms.length > 5;
    final costo = estimarCosto(
      estado: estado,
      fallaPrincipal: fallas.isEmpty ? null : fallas.first['falla'] as String,
      contexto: ctx,
    );
    final reparacion =
        dano == null ? null : _tarjetaReparacion(c, estado, dano.valor);

    return PaginaIOS(
      titulo: 'Resultado',
      tituloAnterior: widget.tituloAnterior,
      tituloGrande: false,
      accion: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (luz != null)
            CupertinoButton(
              padding: const EdgeInsets.symmetric(horizontal: 8),
              minimumSize: const Size(36, 36),
              onPressed: _compartir,
              child: Icon(CupertinoIcons.share, color: c.acento, size: 22),
            ),
          if (widget.desdeHistorial)
            CupertinoButton(
              padding: const EdgeInsets.only(left: 8),
              minimumSize: const Size(36, 36),
              onPressed: _eliminar,
              child: Icon(CupertinoIcons.trash, color: c.peligro, size: 22),
            )
          else
            CupertinoButton(
              padding: const EdgeInsets.only(left: 8),
              minimumSize: const Size(36, 36),
              onPressed: () => Navigator.pop(context),
              child: const Text(
                'Listo',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
        ],
      ),
      hijos: [
        const SizedBox(height: 12),

        Tarjeta(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
          child: Column(
            children: [
              if (luz != null) ...[
                Semaforo(luz: luz),
                const SizedBox(height: 10),
                Text(
                  textoDeLuz(luz, estado),
                  style: TextStyle(
                    color: c.textoSecundario,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ] else ...[
                IconoCirculo(icono: ev.icono, color: ev.color, tamano: 72),
                const SizedBox(height: 14),
                Pildora(ev.etiqueta, color: ev.color),
              ],
              const SizedBox(height: 10),
              Text(
                titulo,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: c.texto,
                  fontSize: 24,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.6,
                ),
              ),
              if (nombre != null || fecha != null) ...[
                const SizedBox(height: 4),
                Text(
                  [
                    if (nombre != null) nombre,
                    if (fecha != null) fechaRelativa(fecha),
                  ].join(' · '),
                  style: TextStyle(color: c.textoSecundario, fontSize: 14),
                ),
              ],
              if (descripcion.isNotEmpty) ...[
                const SizedBox(height: 14),
                Text(
                  descripcion,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: c.texto, fontSize: 15, height: 1.45),
                ),
              ],
              const SizedBox(height: 18),
              Container(height: 0.5, color: c.separador),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Confianza del análisis',
                      style: TextStyle(color: c.textoSecundario, fontSize: 14),
                    ),
                  ),
                  Text(
                    '$confianza%',
                    style: TextStyle(
                      color: c.texto,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              BarraProgreso(valor: confianza / 100, color: ev.color),
              const SizedBox(height: 6),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  confianza >= 80
                      ? 'Resultado muy confiable'
                      : confianza >= 60
                      ? 'Confiabilidad moderada'
                      : 'Confiabilidad baja: conviene volver a grabar',
                  style: TextStyle(color: c.textoSecundario, fontSize: 12.5),
                ),
              ),
            ],
          ),
        ),

        if (widget.grabacionEstandar)
          Aviso(
            icono: CupertinoIcons.info_circle_fill,
            color: c.advertencia,
            titulo: 'Grabación en modo estándar',
            texto:
                'Tu teléfono no permitió desactivar los filtros de audio. El resultado puede ser menos preciso.',
          ),
        if (orientativo && !esSano)
          Aviso(
            icono: CupertinoIcons.lightbulb_fill,
            color: c.acento,
            titulo: 'Resultado orientativo',
            texto:
                'Tómalo como una pista, no como diagnóstico definitivo. Vuelve a grabar en un lugar silencioso y más cerca del motor.',
          ),
        if (advertencias.isNotEmpty)
          Aviso(
            icono: CupertinoIcons.waveform,
            color: c.advertencia,
            titulo: factorCalidad == null
                ? 'Calidad de la grabación'
                : 'Calidad de la grabación · ${(factorCalidad * 100).round()}%',
            texto: advertencias.map((a) => '• $a').join('\n'),
          ),

        if (reparacion != null) ...[
          const TituloSeccion('¿Funcionó la reparación?'),
          reparacion,
        ],

        if (dano != null) ...[
          const TituloSeccion('Nivel de daño'),
          Tarjeta(
            child: GraficaNivelDano(
              valor: dano.valor,
              temprana: dano.temprana,
              avanzada: dano.avanzada,
            ),
          ),
          const TituloSeccion('Daño por tipo de falla'),
          Tarjeta(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                GraficaFallas(
                  porFalla: dano.porFalla,
                  temprana: dano.temprana,
                  avanzada: dano.avanzada,
                ),
                const SizedBox(height: 8),
                Text(
                  'Las líneas punteadas marcan dónde empieza la falla temprana (${dano.temprana.round()}) y la avanzada (${dano.avanzada.round()}).',
                  style: TextStyle(
                    color: c.textoSecundario,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],

        if (fallas.isNotEmpty) ...[
          TituloSeccion(
            esSano ? 'Patrones detectados' : 'Posibles fallas',
            accion: parteDeFalla(fallas.first['falla'] as String) == null
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(30, 30),
                    onPressed: () => Navigator.push(
                      context,
                      CupertinoPageRoute(
                        builder: (_) => ConoceTuVentiladorScreen(
                          parteInicial:
                              parteDeFalla(fallas.first['falla'] as String),
                          tituloAnterior: 'Resultado',
                        ),
                      ),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(CupertinoIcons.question_circle, size: 18),
                        SizedBox(width: 4),
                        Text('¿Qué es?', style: TextStyle(fontSize: 15)),
                      ],
                    ),
                  ),
          ),
          Tarjeta(
            child: Column(
              children: [
                if (fallas.length > 1 && dano == null) ...[
                  SizedBox(
                    height: 170,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        PieChart(
                          PieChartData(
                            sectionsSpace: 2,
                            centerSpaceRadius: 56,
                            startDegreeOffset: -90,
                            sections: [
                              for (final f in fallas)
                                PieChartSectionData(
                                  value: (f['probabilidad'] as int).toDouble(),
                                  color: _colorProb(
                                    c,
                                    f['probabilidad'] as int,
                                  ),
                                  radius: 22,
                                  showTitle: false,
                                ),
                            ],
                          ),
                        ),
                        Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              '$_probPrincipal%',
                              style: TextStyle(
                                color: c.texto,
                                fontSize: 26,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'principal',
                              style: TextStyle(
                                color: c.textoSecundario,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                ],
                for (int i = 0; i < fallas.length; i++) ...[
                  if (i > 0) const SizedBox(height: 14),
                  _filaFalla(c, fallas[i]),
                ],
                if (esSano) ...[
                  const SizedBox(height: 12),
                  Text(
                    'Ninguno supera el umbral de falla; es normal ver algo de energía en estas zonas.',
                    style: TextStyle(
                      color: c.textoSecundario,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],

        if (recs.isNotEmpty) ...[
          const TituloSeccion('Qué hacer'),
          ..._grupoRecs(c, recs, 'ventilador', null),
          ..._grupoRecs(c, recs, 'grabacion', 'Para tu próxima grabación'),
        ],

        if (costo != null) ...[
          const TituloSeccion('¿Lo reparo o compro otro?'),
          TarjetaRepararOComprar(estimacion: costo),
        ],

        if (hayEspectro || hayTiempo)
          const TituloSeccion('Cómo suena tu ventilador'),
        if (hayEspectro)
          Tarjeta(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _tituloGrafica(c, 'Frecuencias', 'Hz'),
                const SizedBox(height: 10),
                GraficaEspectro(
                  hz: espHz,
                  db: espDb,
                  aspasHz: _num(_metricas['frecuenciaAspasHz']),
                  chirridoHz: _num(_metricas['chirridoHz']),
                ),
                const SizedBox(height: 8),
                Text(
                  [
                    'Los picos son tonos fijos del ventilador.',
                    if (_num(_metricas['frecuenciaAspasHz']) != null)
                      '"Aspas" es el tono que hacen las aspas al girar.',
                    if (_num(_metricas['chirridoHz']) != null)
                      '"Chirrido" es un tono agudo típico de un rodamiento seco.',
                    'La zona gris (menos de 60 Hz) es viento y no se usa en el diagnóstico.',
                  ].join(' '),
                  style: TextStyle(
                    color: c.textoSecundario,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        if (hayTiempo)
          Tarjeta(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _tituloGrafica(c, 'Volumen en el tiempo', 'segundos'),
                const SizedBox(height: 10),
                GraficaTiempo(
                  pasoS: nivPaso,
                  rmsDb: nivRms,
                  picoDb: nivPico ?? nivRms,
                ),
                const SizedBox(height: 8),
                Text(
                  'La línea azul es el volumen promedio: si es pareja, el giro es estable. La línea gris marca los golpes; picos aislados que sobresalen mucho indican piezas sueltas.',
                  style: TextStyle(
                    color: c.textoSecundario,
                    fontSize: 12.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),

        const TituloSeccion('Comparado con el anterior'),
        _comparacion(c, estado),

        if (_metricas.isNotEmpty) ...[
          const SizedBox(height: 4),
          Tarjeta(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                FilaLista(
                  icono: CupertinoIcons.chart_bar_alt_fill,
                  colorIcono: const Color(0xFF8E8E93),
                  titulo: 'Detalles técnicos',
                  trailing: AnimatedRotation(
                    turns: _verTecnico ? 0.25 : 0,
                    duration: const Duration(milliseconds: 180),
                    child: Icon(
                      CupertinoIcons.chevron_forward,
                      size: 17,
                      color: c.textoTerciario,
                    ),
                  ),
                  onTap: () => setState(() => _verTecnico = !_verTecnico),
                ),
                if (_verTecnico) _tecnico(c),
              ],
            ),
          ),
        ],

        const SizedBox(height: 16),
        if (luz != null) ...[
          OutlinedButton.icon(
            onPressed: _compartir,
            icon: const Icon(CupertinoIcons.share, size: 19),
            label: const Text('Compartir resultado'),
          ),
          const SizedBox(height: 10),
        ],
        OutlinedButton.icon(
          onPressed: () => Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (_) => ConsejosScreen(
                datosAnalisis: widget.datosAnalisis,
                contexto: ctx,
              ),
            ),
          ),
          icon: const Icon(CupertinoIcons.wrench, size: 19),
          label: const Text('Ver cómo repararlo'),
        ),
        const SizedBox(height: 10),
        if (!widget.desdeHistorial)
          FilledButton(
            onPressed: () => Navigator.pushReplacement(
              context,
              CupertinoPageRoute(
                fullscreenDialog: true,
                builder: (_) => const EscucharRuido(),
              ),
            ),
            child: const Text('Analizar otra vez'),
          ),
      ],
    );
  }

  Widget _tituloGrafica(AppColores c, String titulo, String unidad) => Row(
    children: [
      Expanded(
        child: Text(
          titulo,
          style: TextStyle(
            color: c.texto,
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      const Spacer(),
      Text(unidad, style: TextStyle(color: c.textoTerciario, fontSize: 12)),
    ],
  );

  Widget _filaFalla(AppColores c, Map<String, dynamic> f) {
    final p = f['probabilidad'] as int;
    final color = _colorProb(c, p);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 10,
              height: 10,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                f['falla'] as String,
                style: TextStyle(
                  color: c.texto,
                  fontSize: 15,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Text(
              '$p%',
              style: TextStyle(
                color: color,
                fontSize: 15,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
        const SizedBox(height: 7),
        BarraProgreso(valor: p / 100, color: color, alto: 6),
      ],
    );
  }

  List<Widget> _grupoRecs(
    AppColores c,
    List<_Rec> todas,
    String categoria,
    String? subtitulo,
  ) {
    final items = todas.where((r) => r.categoria == categoria).toList();
    if (items.isEmpty) return [];
    return [
      if (subtitulo != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 6, 4, 8),
          child: Text(
            subtitulo,
            style: TextStyle(
              color: c.textoSecundario,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      Tarjeta(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (int k = 0; k < items.length; k++) ...[
              if (k > 0)
                Padding(
                  padding: const EdgeInsets.only(left: 52),
                  child: Container(height: 0.5, color: c.separador),
                ),
              _filaRec(c, items[k], todas.indexOf(items[k])),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _filaRec(AppColores c, _Rec r, int i) {
    final hecho = i < _hechas.length && _hechas[i];
    final colorPrio = r.prioridad == 'alta'
        ? c.peligro
        : r.prioridad == 'media'
        ? c.advertencia
        : c.acento;
    return InkWell(
      onTap: () => _marcar(i, !hecho),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 16, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 150),
              child: Icon(
                hecho
                    ? CupertinoIcons.checkmark_circle_fill
                    : CupertinoIcons.circle,
                key: ValueKey(hecho),
                color: hecho ? c.exito : c.textoTerciario,
                size: 24,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    r.texto,
                    style: TextStyle(
                      color: hecho ? c.textoSecundario : c.texto,
                      fontSize: 15,
                      height: 1.35,
                      decoration: hecho ? TextDecoration.lineThrough : null,
                      decorationColor: c.textoSecundario,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      Pildora('Prioridad ${r.prioridad}', color: colorPrio),
                      Pildora(
                        _etiquetaPlazo(r.plazo),
                        color: c.textoSecundario,
                      ),
                    ],
                  ),
                  if (r.motivo != null && r.motivo!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      r.motivo!,
                      style: TextStyle(
                        color: c.textoSecundario,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                  ],
                  if (r.pasos.isNotEmpty) _pasos(c, r, i),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _pasos(AppColores c, _Rec r, int i) {
    final abierto = _pasosAbiertos.contains(i);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => setState(() {
            abierto ? _pasosAbiertos.remove(i) : _pasosAbiertos.add(i);
          }),
          child: Padding(
            padding: const EdgeInsets.only(top: 10, bottom: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    abierto
                        ? 'Ocultar pasos'
                        : 'Cómo hacerlo · ${r.pasos.length} pasos',
                    style: TextStyle(
                      color: c.acento,
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: abierto ? 0.25 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(
                    CupertinoIcons.chevron_forward,
                    size: 13,
                    color: c.acento,
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          alignment: Alignment.topCenter,
          child: !abierto
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    children: [
                      for (int k = 0; k < r.pasos.length; k++)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Container(
                                width: 20,
                                height: 20,
                                alignment: Alignment.center,
                                decoration: BoxDecoration(
                                  color: c.tenue(c.acento),
                                  shape: BoxShape.circle,
                                ),
                                child: Text(
                                  '${k + 1}',
                                  style: TextStyle(
                                    color: c.acento,
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  r.pasos[k],
                                  style: TextStyle(
                                    color: c.texto,
                                    fontSize: 13.5,
                                    height: 1.4,
                                  ),
                                ),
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

  Widget? _tarjetaReparacion(AppColores c, String estado, double ahora) {
    final p = _previo;
    final h = p?['recomendacionesHechas'];
    if (p == null || h is! List || !h.contains(true)) return null;
    final dp = p['datosAnalisis'];
    final datosPrev = dp is Map ? Map<String, dynamic>.from(dp) : null;
    final diagPrev = datosPrev?['diagnostico'] is Map
        ? Map<String, dynamic>.from(datosPrev!['diagnostico'] as Map)
        : <String, dynamic>{
            'estado': p['estado'],
            'recomendacionesDetalladas': p['recomendacionesDetalladas'],
            'recomendaciones': p['recomendaciones'],
          };
    final recsPrev = _recsDe(diagPrev);
    final hechas = [
      for (int i = 0; i < h.length && i < recsPrev.length; i++)
        if (h[i] == true && recsPrev[i].categoria == 'ventilador')
          recsPrev[i].texto,
    ];
    if (hechas.isEmpty) return null;
    final antes = danoDeAnalisis(datosPrev)?.valor;
    if (antes == null) return null;

    final estadoPrev =
        p['estado']?.toString() ?? diagPrev['estado']?.toString();
    final dif = (ahora - antes).round();
    final funciono =
        dif <= -8 || (estado == 'sano' && EstadoVisual.esFalla(estadoPrev));
    final empeoro = !funciono && dif >= 8;
    final (IconData icono, Color color, String titulo, String texto) = funciono
        ? (
            CupertinoIcons.checkmark_seal_fill,
            c.exito,
            '¡La reparación funcionó!',
            'El nivel de daño bajó de ${antes.round()} a ${ahora.round()}.',
          )
        : empeoro
        ? (
            CupertinoIcons.arrow_up_right,
            c.peligro,
            'Siguió empeorando',
            'El daño subió de ${antes.round()} a ${ahora.round()}. Puede que la causa sea otra pieza: conviene que lo revise un técnico.',
          )
        : (
            CupertinoIcons.hourglass,
            c.advertencia,
            'Todavía no se nota mejora',
            'El daño casi no cambió (${antes.round()} → ${ahora.round()}). Si ya lo lubricaste, quizá haga falta cambiar la pieza.',
          );
    final temprana = _dano?.temprana ?? 42, avanzada = _dano?.avanzada ?? 70;

    Widget valor(String etiqueta, double v) {
      final col = ColoresSemaforo.deValor(v, temprana, avanzada);
      return Column(
        children: [
          Text(
            etiqueta,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: TextStyle(color: c.textoSecundario, fontSize: 12.5),
          ),
          const SizedBox(height: 4),
          Container(
            width: 64,
            padding: const EdgeInsets.symmetric(vertical: 8),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: col.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              '${v.round()}',
              style: TextStyle(
                color: c.texto,
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      );
    }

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
                    Text(
                      titulo,
                      style: TextStyle(
                        color: c.texto,
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      texto,
                      style: TextStyle(
                        color: c.textoSecundario,
                        fontSize: 13.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Expanded(
                child: valor(
                  'Antes · ${fechaRelativa(p['fechaIso']?.toString())}',
                  antes,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 18, 6, 0),
                child: Icon(
                  CupertinoIcons.arrow_right,
                  color: c.textoTerciario,
                  size: 20,
                ),
              ),
              Expanded(child: valor('Ahora', ahora)),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            'Lo que hiciste',
            style: TextStyle(
              color: c.texto,
              fontSize: 14,
              fontWeight: FontWeight.w600,
            ),
          ),
          for (final t in hechas.take(4))
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(top: 1),
                    child: Icon(
                      CupertinoIcons.checkmark_circle_fill,
                      size: 17,
                      color: c.exito,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      t,
                      style: TextStyle(
                        color: c.textoSecundario,
                        fontSize: 13.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          if (!funciono) ...[
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: () => mostrarBuscarAyuda(
                  context,
                  recomendada: ayudaRecomendada(
                    falla: _fallas.isEmpty
                        ? null
                        : _fallas.first['falla'] as String,
                  ),
                ),
                icon: const Icon(CupertinoIcons.map_pin_ellipse, size: 19),
                label: const Text('Buscar ayuda cerca'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _comparacion(AppColores c, String estado) {
    final previo = _previo;
    if (previo == null) {
      return Tarjeta(
        child: Row(
          children: [
            IconoCirculo(
              icono: CupertinoIcons.chart_bar_alt_fill,
              color: c.textoSecundario,
              tamano: 40,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Text(
                'Es el primer análisis de este ventilador. La próxima vez verás aquí si mejoró o empeoró.',
                style: TextStyle(
                  color: c.textoSecundario,
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
            ),
          ],
        ),
      );
    }
    final estadoPrevio = previo['estado']?.toString() ?? '';
    final fallasPrev = previo['posiblesFallas'] is List
        ? previo['posiblesFallas'] as List
        : const [];
    int probPrev = 0;
    for (final f in fallasPrev) {
      if (f is Map) {
        final p = (f['probabilidad'] as num?)?.round() ?? 0;
        if (p > probPrev) probPrev = p;
      }
    }
    final sa = _severidad(estado), sp = _severidad(estadoPrevio);
    final (
      String texto,
      IconData icono,
      Color color,
    ) = (sa > sp || _probPrincipal > probPrev + 5)
        ? ('Empeoró', CupertinoIcons.arrow_down_right, c.peligro)
        : (sa < sp || _probPrincipal < probPrev - 5)
        ? ('Mejoró', CupertinoIcons.arrow_up_right, c.exito)
        : ('Sin cambios', CupertinoIcons.arrow_right, c.textoSecundario);
    final evPrev = EstadoVisual.de(context, estadoPrevio);
    final evAct = EstadoVisual.de(context, estado);

    return Tarjeta(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconoCirculo(icono: icono, color: color, tamano: 40),
              const SizedBox(width: 12),
              Text(
                texto,
                style: TextStyle(
                  color: c.texto,
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _filaComparacion(
            c,
            'Antes · ${fechaRelativa(previo['fechaIso']?.toString())}',
            evPrev,
            probPrev,
          ),
          const SizedBox(height: 8),
          _filaComparacion(c, 'Ahora', evAct, _probPrincipal),
        ],
      ),
    );
  }

  Widget _filaComparacion(AppColores c, String cuando, EstadoVisual ev, int p) {
    return Row(
      children: [
        Expanded(
          child: Text(
            cuando,
            style: TextStyle(color: c.textoSecundario, fontSize: 13.5),
          ),
        ),
        Pildora(ev.etiqueta, color: ev.color),
        const SizedBox(width: 8),
        SizedBox(
          width: 40,
          child: Text(
            '$p%',
            textAlign: TextAlign.right,
            style: TextStyle(
              color: c.texto,
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }

  Widget _tecnico(AppColores c) {
    final m = _metricas;
    String fmt(dynamic v, [String unidad = '']) {
      if (v == null) return '—';
      if (v is bool) return v ? 'Sí' : 'No';
      if (v is num) {
        final t = v % 1 == 0 ? v.toInt().toString() : v.toStringAsFixed(2);
        return unidad.isEmpty ? t : '$t $unidad';
      }
      return v.toString();
    }

    String entero(dynamic v, [String unidad = '']) {
      if (v is! num) return '—';
      final t = v.round().toString();
      return unidad.isEmpty ? t : '$t $unidad';
    }

    final huella = m['huellaVentilador'];
    final armAspas = m['armonicosAspas'];
    final segmentos = m['segmentos'];

    final secciones =
        <(String, List<(String, String)>)>[
              (
                'Ventilador',
                [
                  (
                    'Huella de ventilador',
                    huella is num ? '${huella.round()} / 100' : '—',
                  ),
                  ('Tono de aspas', entero(m['frecuenciaAspasHz'], 'Hz')),
                  (
                    'Armónicos del tono',
                    armAspas is num && armAspas > 0
                        ? '${armAspas.round()}'
                        : '—',
                  ),
                  ('Velocidad estimada', entero(m['rpmEstimadas'], 'rpm')),
                  ('Aspas estimadas', entero(m['aspasEstimadas'])),
                ],
              ),
              (
                'Señales de falla',
                [
                  ('Pulsación por vuelta', fmt(m['modulacionGiroPct'], '%')),
                  ('Golpes por segundo', fmt(m['impulsosPorSegundo'])),
                  ('Chirrido', entero(m['chirridoHz'], 'Hz')),
                  (
                    'Frecuencia de impacto',
                    fmt(m['frecuenciaImpactoHz'], 'Hz'),
                  ),
                  ('Prominencia', fmt(m['prominenciaDb'], 'dB')),
                  ('Curtosis', fmt(m['curtosis'])),
                  ('Factor de cresta', fmt(m['factorCresta'])),
                ],
              ),
              (
                'Grabación',
                [
                  ('Viento en el micrófono', entero(m['vientoPct'], '%')),
                  (
                    'Falla presente en',
                    m['consistenciaPct'] is num && m['consistenciaPct'] > 0
                        ? '${(m['consistenciaPct'] as num).round()} % de los tramos'
                        : '—',
                  ),
                  (
                    'Tramos analizados',
                    segmentos is num && segmentos > 0
                        ? '${segmentos.round()} de 2 s'
                        : '—',
                  ),
                  ('Duración', fmt(m['duracionSegundos'], 's')),
                ],
              ),
            ]
            .map((s) => (s.$1, s.$2.where((f) => f.$2 != '—').toList()))
            .where((s) => s.$2.isNotEmpty)
            .toList();

    final contexto = _diag['contextoAplicado'];
    final ajustes = contexto is Map && contexto['ajustes'] is List
        ? (contexto['ajustes'] as List).map((e) => '$e').toList()
        : <String>[];
    final detalle = _diag['detalle']?.toString();

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (detalle != null && detalle.isNotEmpty) ...[
            Text(
              detalle,
              style: TextStyle(
                color: c.textoSecundario,
                fontSize: 13,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
          ],
          for (final (i, s) in secciones.indexed) ...[
            Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 2),
              child: Text(
                s.$1.toUpperCase(),
                style: TextStyle(
                  color: c.textoTerciario,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.4,
                ),
              ),
            ),
            for (final f in s.$2)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        f.$1,
                        style: TextStyle(
                          color: c.textoSecundario,
                          fontSize: 14,
                        ),
                      ),
                    ),
                    Text(
                      f.$2,
                      style: TextStyle(
                        color: c.texto,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
          ],
          if (ajustes.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Ajustes por el contexto de tu ventilador',
              style: TextStyle(
                color: c.texto,
                fontSize: 13.5,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 4),
            for (final a in ajustes)
              Padding(
                padding: const EdgeInsets.only(top: 3),
                child: Text(
                  '• $a',
                  style: TextStyle(
                    color: c.textoSecundario,
                    fontSize: 13,
                    height: 1.35,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }
}
