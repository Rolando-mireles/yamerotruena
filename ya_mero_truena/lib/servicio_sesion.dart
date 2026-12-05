import 'package:flutter/foundation.dart';

import 'almacen_local.dart';
import 'cliente_api.dart';
import 'google/sesion_google.dart';
import 'servicio_avisos.dart';
import 'servicio_historial.dart';

class Usuario {
  final int? id;
  final String nombre;
  final String correo;
  final DateTime creado;

  final bool conGoogle;

  final bool tieneContrasena;

  const Usuario({
    this.id,
    required this.nombre,
    required this.correo,
    required this.creado,
    this.conGoogle = false,
    this.tieneContrasena = true,
  });

  String get primerNombre {
    final partes = nombre.trim().split(RegExp(r'\s+'));
    return partes.isEmpty || partes.first.isEmpty ? 'de nuevo' : partes.first;
  }

  String get iniciales {
    final partes = nombre
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (partes.isEmpty) return '?';
    if (partes.length == 1) return partes.first[0].toUpperCase();
    return (partes[0][0] + partes[1][0]).toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'nombre': nombre,
        'correo': correo,
        'creado': creado.toIso8601String(),
        'conGoogle': conGoogle,
        'tieneContrasena': tieneContrasena,
      };

  factory Usuario.fromJson(Map<String, dynamic> j) => Usuario(
        id: (j['id'] as num?)?.toInt(),
        nombre: j['nombre']?.toString() ?? '',
        correo: j['correo']?.toString() ?? '',
        creado: DateTime.tryParse(j['creado']?.toString() ?? '') ??
            DateTime.now(),
        conGoogle: j['conGoogle'] == true,
        tieneContrasena: j['tieneContrasena'] != false,
      );
}

class ErrorSesion implements Exception {
  final String mensaje;
  const ErrorSesion(this.mensaje);
  @override
  String toString() => mensaje;
}

class CorreoSinVerificar extends ErrorSesion {
  final String correo;

  final int espera;
  const CorreoSinVerificar(super.mensaje, {required this.correo, this.espera = 60});
}

enum PropositoCodigo { registro, recuperar }

class ServicioSesion {
  static const _claveSesion = 'sesion';

  static final ValueNotifier<Usuario?> usuario = ValueNotifier<Usuario?>(null);

  static final ValueNotifier<int> sesionExpirada = ValueNotifier<int>(0);

  static bool get haySesion => usuario.value != null;

  static Future<void> inicializar() async {
    ClienteApi.alExpirarSesion = _expirar;
    final datos = await AlmacenLocal.leer(_claveSesion);
    final token = datos?['token']?.toString();
    final u = datos?['usuario'];
    if (token == null || u is! Map) return;
    ClienteApi.token = token;
    usuario.value = Usuario.fromJson(Map<String, dynamic>.from(u));
    _refrescarPerfil();
  }

  static Future<void> _refrescarPerfil() async {
    try {
      final r = await ClienteApi.get('/auth/yo');
      await _guardar(ClienteApi.token!, r['usuario']);
    } catch (_) {}
  }

  static String? validarCorreo(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Escribe tu correo';
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]{2,}$').hasMatch(t)) {
      return 'Correo no válido';
    }
    return null;
  }

  static String? validarContrasena(String? v) {
    final t = v ?? '';
    if (t.isEmpty) return 'Escribe tu contraseña';
    if (t.length < 6) return 'Mínimo 6 caracteres';
    return null;
  }

  static String? validarNombre(String? v) {
    final t = v?.trim() ?? '';
    if (t.isEmpty) return 'Escribe tu nombre';
    if (t.length < 2) return 'Nombre muy corto';
    return null;
  }

  static Future<Usuario> iniciarSesion({
    required String correo,
    required String contrasena,
  }) async {
    final e = validarCorreo(correo) ?? validarContrasena(contrasena);
    if (e != null) throw ErrorSesion(e);
    final r = await _llamar(() => ClienteApi.post('/auth/login', {
          'correo': correo.trim().toLowerCase(),
          'contrasena': contrasena,
        }));
    return _guardar(r['token'].toString(), r['usuario']);
  }

  static Future<Usuario> verificarCorreo({
    required String correo,
    required String codigo,
  }) async {
    final limpio = codigo.replaceAll(RegExp(r'\D'), '');
    if (limpio.length != 6) {
      throw const ErrorSesion('Escribe los 6 dígitos del código');
    }
    final r = await _llamar(() => ClienteApi.post('/auth/verificar', {
          'correo': correo,
          'codigo': limpio,
        }));
    return _guardar(r['token'].toString(), r['usuario']);
  }

  static Future<int> reenviarCodigo({
    required String correo,
    required PropositoCodigo proposito,
  }) async {
    final r = await _llamar(() => ClienteApi.post('/auth/reenviar-codigo', {
          'correo': correo,
          'proposito': proposito.name,
        }));
    return (r['espera'] as num?)?.toInt() ?? 60;
  }

  static Future<int> solicitarRecuperacion(String correo) async {
    final e = validarCorreo(correo);
    if (e != null) throw ErrorSesion(e);
    final r = await _llamar(() => ClienteApi.post(
        '/auth/recuperar', {'correo': correo.trim().toLowerCase()}));
    return (r['espera'] as num?)?.toInt() ?? 60;
  }

  static Future<Usuario> restablecerContrasena({
    required String correo,
    required String codigo,
    required String nueva,
  }) async {
    final limpio = codigo.replaceAll(RegExp(r'\D'), '');
    if (limpio.length != 6) {
      throw const ErrorSesion('Escribe los 6 dígitos del código');
    }
    final e = validarContrasena(nueva);
    if (e != null) throw ErrorSesion(e);
    final r = await _llamar(() => ClienteApi.post('/auth/restablecer', {
          'correo': correo,
          'codigo': limpio,
          'nueva': nueva,
        }));
    return _guardar(r['token'].toString(), r['usuario']);
  }

  static Future<Usuario> entrarConGoogle(String idToken) async {
    final r = await _llamar(
        () => ClienteApi.post('/auth/google', {'idToken': idToken}));
    return _guardar(r['token'].toString(), r['usuario']);
  }

  static Future<Never> registrar({
    required String nombre,
    required String correo,
    required String contrasena,
  }) async {
    final e = validarNombre(nombre) ??
        validarCorreo(correo) ??
        validarContrasena(contrasena);
    if (e != null) throw ErrorSesion(e);
    final r = await _llamar(() => ClienteApi.post('/auth/registro', {
          'nombre': nombre.trim(),
          'correo': correo.trim().toLowerCase(),
          'contrasena': contrasena,
        }));
    throw _pendiente(r);
  }

  static Future<void> actualizarPerfil({required String nombre}) async {
    final e = validarNombre(nombre);
    if (e != null) throw ErrorSesion(e);
    final r = await _llamar(
        () => ClienteApi.patch('/auth/yo', {'nombre': nombre.trim()}));
    await _guardar(ClienteApi.token!, r['usuario']);
  }

  static Future<void> cambiarContrasena({
    required String actual,
    required String nueva,
  }) async {
    if (actual.isEmpty) throw const ErrorSesion('Escribe tu contraseña actual');
    final e = validarContrasena(nueva);
    if (e != null) throw ErrorSesion(e);
    if (actual == nueva) {
      throw const ErrorSesion('La nueva contraseña debe ser distinta');
    }
    await _llamar(() => ClienteApi.post(
        '/auth/cambiar-contrasena', {'actual': actual, 'nueva': nueva}));
  }

  static Future<void> cerrarSesion() async {
    if (usuario.value?.conGoogle == true) await SesionGoogle.cerrar();
    await ServicioAvisos.cancelarTodos();
    ClienteApi.token = null;
    usuario.value = null;
    await AlmacenLocal.borrar(_claveSesion);
    await ServicioHistorial.limpiarCache();
  }

  static void _expirar() {
    if (!haySesion) return;
    cerrarSesion();
    sesionExpirada.value++;
  }

  static Future<Map<String, dynamic>> _llamar(
      Future<Map<String, dynamic>> Function() f) async {
    try {
      return await f();
    } on ErrorApi catch (e) {
      if (e.datos['pendienteVerificacion'] == true) throw _pendiente(e.datos);
      throw ErrorSesion(e.mensaje);
    }
  }

  static CorreoSinVerificar _pendiente(Map<String, dynamic> d) =>
      CorreoSinVerificar(
        d['mensaje']?.toString() ?? 'Te enviamos un código a tu correo.',
        correo: d['correo']?.toString() ?? '',
        espera: (d['espera'] as num?)?.toInt() ?? 60,
      );

  static Future<Usuario> _guardar(String token, dynamic datosUsuario) async {
    final u = Usuario.fromJson(Map<String, dynamic>.from(datosUsuario as Map));
    ClienteApi.token = token;
    usuario.value = u;
    await AlmacenLocal.escribir(_claveSesion, {
      'token': token,
      'usuario': u.toJson(),
    });
    return u;
  }
}
