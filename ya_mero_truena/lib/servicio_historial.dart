import 'package:flutter/foundation.dart' show ValueNotifier, debugPrint;

import 'almacen_local.dart';
import 'cliente_api.dart';
import 'modelo_contexto.dart';

class ServicioHistorial {
  static const _claveCache = 'cache_historial';

  static final ValueNotifier<int> cambios = ValueNotifier<int>(0);
  static void _avisarCambio() => cambios.value++;

  static List<Map<String, dynamic>>? _analisis;
  static List<Map<String, dynamic>>? _ventiladores;

  static Future<void> _cargarCache() async {
    if (_analisis != null && _ventiladores != null) return;
    final d = await AlmacenLocal.leer(_claveCache);
    List<Map<String, dynamic>> lista(dynamic v) => v is List
        ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
        : <Map<String, dynamic>>[];
    _analisis ??= lista(d?['analisis']);
    _ventiladores ??= lista(d?['ventiladores']);
  }

  static Future<void> _guardarCache() => AlmacenLocal.escribir(_claveCache, {
        'analisis': _analisis ?? [],
        'ventiladores': _ventiladores ?? [],
      });

  static Future<void> limpiarCache() async {
    _analisis = null;
    _ventiladores = null;
    await AlmacenLocal.borrar(_claveCache);
    _avisarCambio();
  }

  static List<Map<String, dynamic>> _listaDe(dynamic v) => v is List
      ? v.whereType<Map>().map((m) => Map<String, dynamic>.from(m)).toList()
      : <Map<String, dynamic>>[];

  static Future<List<Map<String, dynamic>>> historialLocal() async {
    await _cargarCache();
    return List<Map<String, dynamic>>.from(_analisis!);
  }

  static Map<String, dynamic> construirRegistro({
    required Map<String, dynamic> datosAnalisis,
    ContextoVentilador? contexto,
    Map<String, dynamic>? contextoJson,
    DateTime? fecha,
  }) {
    final diag = datosAnalisis['diagnostico'] is Map
        ? Map<String, dynamic>.from(datosAnalisis['diagnostico'] as Map)
        : <String, dynamic>{};
    final ctx = contexto?.toJson() ?? contextoJson ?? <String, dynamic>{};
    final ahora = fecha ?? DateTime.now();
    return {
      'fechaIso': ahora.toIso8601String(),
      'ventiladorId': ctx['ventiladorId']?.toString() ?? 'ventilador-1',
      'ventiladorNombre': ctx['nombre']?.toString() ?? 'Mi ventilador',
      'estado': diag['estado']?.toString(),
      'titulo': diag['titulo']?.toString(),
      'confianza': (diag['confianza'] as num?)?.toInt(),
      'posiblesFallas': diag['posiblesFallas'],
      'recomendaciones': diag['recomendaciones'],
      'recomendacionesDetalladas': diag['recomendacionesDetalladas'],
      'metricas': diag['metricas'],
      'calidad': diag['calidadGrabacion'],
      'contexto': ctx,
      'datosAnalisis': datosAnalisis,
      'recomendacionesHechas': <bool>[],
    };
  }

  static Future<Map<String, dynamic>> guardarAnalisis(
      Map<String, dynamic> registro) async {
    await _cargarCache();
    _analisis!.insert(0, registro);
    try {
      await ClienteApi.post('/historial/analisis', {'registro': registro});
    } catch (e) {
      debugPrint('[YMT] Análisis pendiente de subir: $e');
      registro['pendiente'] = true;
    }
    await _guardarCache();
    _avisarCambio();
    return registro;
  }

  static Future<Map<String, dynamic>> guardarAnalisisDesdeRespuesta({
    required Map<String, dynamic> datosAnalisis,
    ContextoVentilador? contexto,
    Map<String, dynamic>? contextoJson,
  }) {
    return guardarAnalisis(construirRegistro(
      datosAnalisis: datosAnalisis,
      contexto: contexto,
      contextoJson: contextoJson,
    ));
  }

  static Future<void> _subirPendientes() async {
    final pendientes =
        (_analisis ?? []).where((r) => r['pendiente'] == true).toList();
    for (final r in pendientes) {
      final copia = Map<String, dynamic>.from(r)..remove('pendiente');
      await ClienteApi.post('/historial/analisis', {'registro': copia});
      r.remove('pendiente');
    }
  }

  static Future<List<Map<String, dynamic>>> cargarHistorial() async {
    await _cargarCache();
    try {
      await _subirPendientes();
      final r = await ClienteApi.get('/historial/analisis');
      _analisis = _listaDe(r['analisis']);
      await _guardarCache();
    } catch (e) {
      debugPrint('[YMT] Historial sin conexión, usando copia local: $e');
    }
    return List<Map<String, dynamic>>.from(_analisis!);
  }

  static Future<List<Map<String, dynamic>>> listarPorVentilador(
      String ventiladorId) async {
    await _cargarCache();
    return _analisis!
        .where((r) => (r['ventiladorId']?.toString() ?? '') == ventiladorId)
        .toList();
  }

  static Future<Map<String, dynamic>?> ultimoAnalisisDe(
      String ventiladorId) async {
    final lista = await listarPorVentilador(ventiladorId);
    return lista.isEmpty ? null : lista.first;
  }

  static Future<Map<String, dynamic>?> analisisAnteriorA(
      Map<String, dynamic> registro) async {
    final id = registro['ventiladorId']?.toString();
    final fecha = registro['fechaIso']?.toString() ?? '';
    if (id == null) return null;
    for (final r in await listarPorVentilador(id)) {
      if ((r['fechaIso']?.toString() ?? '').compareTo(fecha) < 0) return r;
    }
    return null;
  }

  static Future<void> marcarRecomendacionHecha({
    required String fechaIso,
    required int indice,
    required bool hecho,
  }) async {
    await _cargarCache();
    final i = _analisis!.indexWhere((r) => r['fechaIso']?.toString() == fechaIso);
    if (i < 0) return;
    final registro = _analisis![i];
    final total = (registro['recomendacionesDetalladas'] is List)
        ? (registro['recomendacionesDetalladas'] as List).length
        : ((registro['recomendaciones'] is List)
            ? (registro['recomendaciones'] as List).length
            : 0);
    final hechas = <bool>[
      ...((registro['recomendacionesHechas'] is List)
          ? (registro['recomendacionesHechas'] as List).map((e) => e == true)
          : const <bool>[]),
      ...List<bool>.filled(total, false),
    ].take(total).toList();
    if (indice < 0 || indice >= hechas.length) return;
    hechas[indice] = hecho;
    registro['recomendacionesHechas'] = hechas;
    await _guardarCache();
    try {
      await ClienteApi.patch(
        '/historial/analisis/${Uri.encodeComponent(fechaIso)}',
        {'recomendacionesHechas': hechas},
      );
    } catch (e) {
      debugPrint('[YMT] No se pudo guardar el ✓ en el servidor: $e');
    }
    _avisarCambio();
  }

  static Future<void> eliminarAnalisis(String fechaIso) async {
    await _cargarCache();
    final registro = _analisis!.firstWhere(
        (r) => r['fechaIso']?.toString() == fechaIso,
        orElse: () => {});
    if (registro['pendiente'] != true) {
      await ClienteApi.delete(
          '/historial/analisis/${Uri.encodeComponent(fechaIso)}');
    }
    _analisis!.removeWhere((r) => r['fechaIso']?.toString() == fechaIso);
    await _guardarCache();
    _avisarCambio();
  }

  static Future<void> borrarTodo() async {
    await ClienteApi.delete('/historial/todo');
    _analisis = [];
    _ventiladores = [];
    await _guardarCache();
    _avisarCambio();
  }

  static Future<List<ContextoVentilador>> listarVentiladores() async {
    await _cargarCache();
    try {
      final r = await ClienteApi.get('/historial/ventiladores');
      _ventiladores = _listaDe(r['ventiladores']);
      await _guardarCache();
    } catch (_) {}
    return _ventiladores!.map((m) {
      try {
        return ContextoVentilador.fromJson(m);
      } catch (_) {
        return ContextoVentilador.vacio();
      }
    }).toList();
  }

  static Future<void> guardarVentilador(ContextoVentilador ventilador) async {
    await _cargarCache();
    _ventiladores!
      ..removeWhere((m) => m['ventiladorId']?.toString() == ventilador.ventiladorId)
      ..insert(0, ventilador.toJson());
    await _guardarCache();
    try {
      await ClienteApi.put(
        '/historial/ventiladores/${Uri.encodeComponent(ventilador.ventiladorId)}',
        {'ventilador': ventilador.toJson()},
      );
    } catch (e) {
      debugPrint('[YMT] Ventilador pendiente de subir: $e');
    }
    _avisarCambio();
  }

  static Future<ContextoVentilador?> ultimoVentilador() async {
    final lista = await listarVentiladores();
    return lista.isEmpty ? null : lista.first;
  }
}
