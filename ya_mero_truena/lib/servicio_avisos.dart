import 'dart:async';
import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'preferencias.dart';
import 'servicio_historial.dart';

class ServicioAvisos {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _listo = false;

  static bool get disponibles =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  static const _idRevision = 1;
  static const _idPrueba = 2;
  static const _idConsejos = 100;
  static const _idSeguimiento = 1000;

  static const _diasRevision = 30;
  static const _semanasConsejos = 8;

  static const consejos = [
    'El polvo en las aspas pesa y las desbalancea. Límpialas con un trapo húmedo cada mes (desconectado).',
    'Un zumbido que sube con la velocidad suele venir de los rodamientos. Grábalo para ver cómo va.',
    'Si tu ventilador tarda en arrancar o pierde fuerza, puede ser el capacitor. Revisa la guía en Consejos.',
    'Un “clac” rítmico suele ser un tornillo flojo en las aspas o la base. Apriétalo con el ventilador desconectado.',
    'Para un buen análisis: graba en silencio, a 10 cm del motor y sin mover el teléfono.',
    'Si huele a quemado o se calienta mucho, apágalo y desconéctalo antes de revisarlo.',
    'No uses WD-40 en los rodamientos: quita la grasa. Usa aceite ligero para máquinas de coser.',
    'Revisa que la base esté firme y nivelada: la vibración desgasta el motor más rápido.',
  ];

  static const _canal = AndroidNotificationDetails(
    'ymt_avisos',
    'Avisos de YaMeroTruena',
    channelDescription:
        'Recordatorios para revisar tus ventiladores y consejos de cuidado.',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    icon: 'ic_notificacion',
    color: Color(0xFF003B78),
    styleInformation: BigTextStyleInformation(''),
  );
  static const _detalles = NotificationDetails(android: _canal);

  static Future<void> inicializar() async {
    if (!disponibles || _listo) return;
    try {
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notificacion'),
        ),
      );
      _listo = true;
      ServicioHistorial.cambios.addListener(_alCambiarHistorial);
      await reprogramar();
    } catch (e) {
      debugPrint('[YMT] Avisos no disponibles: $e');
    }
  }

  static AndroidFlutterLocalNotificationsPlugin? get _android => _plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();

  static Future<bool> permitidas() async {
    if (!disponibles) return false;
    return await _android?.areNotificationsEnabled() ?? false;
  }

  static Future<bool> pedirPermiso() async {
    if (!disponibles) return false;
    if (await permitidas()) return true;
    return await _android?.requestNotificationsPermission() ?? false;
  }

  static Timer? _espera;
  static void _alCambiarHistorial() {
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 500), reprogramar);
  }

  static Future<void> pedirPermisoUnaVez() async {
    if (!disponibles || Preferencias.permisoAvisosPedido) return;
    Preferencias.permisoAvisosPedido = true;
    await Preferencias.guardar();
    if (Preferencias.avisosActivos) await pedirPermiso();
  }

  static Future<bool> probar() async {
    if (!disponibles || !await pedirPermiso()) return false;
    await _plugin.show(
      id: _idPrueba,
      title: 'Así se verán tus avisos',
      body: 'Te recordaremos revisar tus ventiladores. Puedes cambiarlo en Perfil › Avisos.',
      notificationDetails: _detalles,
    );
    return true;
  }

  static Future<void> reprogramar({bool pedirPermisoSiFalta = false}) async {
    if (!disponibles || !_listo) return;
    try {
      await _plugin.cancelAll();
      if (!Preferencias.avisosActivos) return;
      if (pedirPermisoSiFalta) await pedirPermiso();

      final historial = await ServicioHistorial.historialLocal();
      final ahora = DateTime.now();

      if (Preferencias.avisoMantenimiento) {
        await _programarRevision(historial, ahora);
      }
      if (Preferencias.avisoFallas) {
        await _programarSeguimientos(historial, ahora);
      }
      if (Preferencias.avisoConsejos) {
        await _programarConsejos(ahora);
      }
    } catch (e) {
      debugPrint('[YMT] No se pudieron programar los avisos: $e');
    }
  }

  static Future<void> cancelarTodos() async {
    if (!disponibles || !_listo) return;
    await _plugin.cancelAll();
  }

  static Future<void> _programarRevision(
      List<Map<String, dynamic>> historial, DateTime ahora) async {
    final ultimo = historial.isEmpty ? null : historial.first;
    final fecha = DateTime.tryParse(ultimo?['fechaIso']?.toString() ?? '');
    final nombre = ultimo?['ventiladorNombre']?.toString();
    var cuando = _aLas(
      (fecha ?? ahora).add(const Duration(days: _diasRevision)),
      18,
    );
    if (!cuando.isAfter(ahora)) cuando = _aLas(ahora.add(const Duration(days: 1)), 18);
    await _programar(
      _idRevision,
      cuando,
      '¿Cómo sigue tu ventilador?',
      fecha == null
          ? 'Analiza tu ventilador: en 10 segundos sabrás si algo anda mal.'
          : 'Ya pasó un mes desde tu último análisis${nombre != null ? ' de $nombre' : ''}. '
              'Grábalo de nuevo para ver si cambió algo.',
    );
  }

  static Future<void> _programarSeguimientos(
      List<Map<String, dynamic>> historial, DateTime ahora) async {
    final vistos = <String>{};
    for (final r in historial) {
      final id = r['ventiladorId']?.toString() ?? 'ventilador-1';
      if (!vistos.add(id)) continue;
      final estado = r['estado']?.toString();
      final dias = switch (estado) {
        'falla_avanzada' => 2,
        'falla_temprana' => 7,
        _ => null,
      };
      if (dias == null) continue;
      final fecha = DateTime.tryParse(r['fechaIso']?.toString() ?? '');
      if (fecha == null) continue;
      final cuando = _aLas(fecha.add(Duration(days: dias)), 18);
      if (!cuando.isAfter(ahora)) continue;
      final nombre = r['ventiladorNombre']?.toString() ?? 'tu ventilador';
      final falla = r['titulo']?.toString() ?? 'una falla';
      await _programar(
        _idSeguimiento + (id.hashCode.abs() % 9000),
        cuando,
        estado == 'falla_avanzada'
            ? 'Revisa $nombre otra vez'
            : 'Seguimiento de $nombre',
        'En tu último análisis salió: ${falla.toLowerCase()}. '
            'Vuelve a grabarlo para ver si empeoró o si ya quedó bien.',
      );
    }
  }

  static Future<void> _programarConsejos(DateTime ahora) async {
    final semana = ahora.difference(DateTime(2026)).inDays ~/ 7;
    var cuando = _aLas(ahora, 11);
    if (!cuando.isAfter(ahora.add(const Duration(hours: 1)))) {
      cuando = cuando.add(const Duration(days: 7));
    }
    for (int i = 0; i < _semanasConsejos; i++) {
      await _programar(
        _idConsejos + i,
        cuando.add(Duration(days: 7 * i)),
        'Consejo de cuidado',
        consejos[(semana + i) % consejos.length],
      );
    }
  }

  static DateTime _aLas(DateTime d, int hora) =>
      DateTime(d.year, d.month, d.day, hora);

  static Future<void> _programar(
      int id, DateTime cuandoLocal, String titulo, String cuerpo) {
    return _plugin.zonedSchedule(
      id: id,
      scheduledDate: tz.TZDateTime.from(cuandoLocal, tz.UTC),
      notificationDetails: _detalles,
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      title: titulo,
      body: cuerpo,
    );
  }
}
