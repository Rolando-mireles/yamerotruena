import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'servicio_servidor.dart';

class ErrorApi implements Exception {
  final String mensaje;

  final int codigo;

  final Map<String, dynamic> datos;
  const ErrorApi(this.mensaje, {this.codigo = 0, this.datos = const {}});

  bool get sinConexion => codigo == 0;
  bool get noAutorizado => codigo == 401;

  @override
  String toString() => mensaje;
}

class ClienteApi {
  static String? token;

  static void Function()? alExpirarSesion;

  static Future<Map<String, dynamic>> get(String ruta) => _enviar('GET', ruta);
  static Future<Map<String, dynamic>> post(String ruta, [Object? cuerpo]) =>
      _enviar('POST', ruta, cuerpo);
  static Future<Map<String, dynamic>> put(String ruta, [Object? cuerpo]) =>
      _enviar('PUT', ruta, cuerpo);
  static Future<Map<String, dynamic>> patch(String ruta, [Object? cuerpo]) =>
      _enviar('PATCH', ruta, cuerpo);
  static Future<Map<String, dynamic>> delete(String ruta) =>
      _enviar('DELETE', ruta);

  static Future<Map<String, dynamic>> _enviar(
    String metodo,
    String ruta, [
    Object? cuerpo,
  ]) async {
    final peticion =
        http.Request(metodo, Uri.parse('${ServicioServidor.urlBase}$ruta'));
    peticion.headers['Content-Type'] = 'application/json';
    peticion.headers['Accept'] = 'application/json';
    if (token != null) peticion.headers['Authorization'] = 'Bearer $token';
    if (cuerpo != null) peticion.body = jsonEncode(cuerpo);

    http.Response r;
    try {
      r = await http.Response.fromStream(
          await peticion.send().timeout(const Duration(seconds: 15)));
    } on TimeoutException {
      throw const ErrorApi('El servidor tardó demasiado en responder.');
    } catch (_) {
      throw const ErrorApi(
          'Sin conexión con el servidor. Revisa tu internet e intenta de nuevo.');
    }

    Map<String, dynamic> datos = {};
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is Map) datos = Map<String, dynamic>.from(d);
    } catch (_) {}

    if (r.statusCode >= 200 && r.statusCode < 300) return datos;

    if (r.statusCode == 401 && token != null) alExpirarSesion?.call();
    throw ErrorApi(
      datos['mensaje']?.toString() ??
          'El servidor respondió con un error (${r.statusCode}).',
      codigo: r.statusCode,
      datos: datos,
    );
  }
}
