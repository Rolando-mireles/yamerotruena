import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path_provider/path_provider.dart';

import 'almacen_web_stub.dart' if (dart.library.js_interop) 'almacen_web.dart';

class AlmacenLocal {
  static final Map<String, Map<String, dynamic>> _memoria = {};

  static Future<File?> _archivo(String nombre) async {
    if (kIsWeb) return null;
    final dir = await getApplicationDocumentsDirectory();
    return File('${dir.path}/$nombre.json');
  }

  static Future<Map<String, dynamic>?> leer(String nombre) async {
    if (kIsWeb) {
      final m = _memoria[nombre];
      if (m != null) return Map<String, dynamic>.from(m);
      try {
        final texto = leerWeb(nombre);
        if (texto == null) return null;
        final datos = jsonDecode(texto);
        if (datos is! Map) return null;
        _memoria[nombre] = Map<String, dynamic>.from(datos);
        return Map<String, dynamic>.from(datos);
      } catch (_) {
        return null;
      }
    }
    try {
      final f = await _archivo(nombre);
      if (f == null || !await f.exists()) return null;
      final datos = jsonDecode(await f.readAsString());
      return datos is Map ? Map<String, dynamic>.from(datos) : null;
    } catch (_) {
      return null;
    }
  }

  static Future<void> escribir(String nombre, Map<String, dynamic> datos) async {
    if (kIsWeb) {
      _memoria[nombre] = Map<String, dynamic>.from(datos);
      try {
        escribirWeb(nombre, jsonEncode(datos));
      } catch (_) {}
      return;
    }
    try {
      final f = await _archivo(nombre);
      if (f == null) return;
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(jsonEncode(datos), flush: true);
      await tmp.rename(f.path);
    } catch (_) {}
  }

  static Future<void> borrar(String nombre) async {
    if (kIsWeb) {
      _memoria.remove(nombre);
      try {
        borrarWeb(nombre);
      } catch (_) {}
      return;
    }
    try {
      final f = await _archivo(nombre);
      if (f != null && await f.exists()) await f.delete();
    } catch (_) {}
  }
}
