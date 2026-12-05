import 'dart:js_interop';
import 'dart:js_interop_unsafe';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

bool puedeCompartirArchivos() {
  final nav = web.window.navigator as JSObject;
  if (!nav.has('share') || !nav.has('canShare')) return false;
  try {
    final prueba = web.File(
      [Uint8List(1).toJS].toJS,
      'prueba.png',
      web.FilePropertyBag(type: 'image/png'),
    );
    return web.window.navigator
        .canShare(web.ShareData(files: [prueba].toJS));
  } catch (_) {
    return false;
  }
}

void descargarArchivo(Uint8List bytes, String nombre, String tipo) {
  final blob = web.Blob([bytes.toJS].toJS, web.BlobPropertyBag(type: tipo));
  final url = web.URL.createObjectURL(blob);
  final a = web.document.createElement('a') as web.HTMLAnchorElement
    ..href = url
    ..download = nombre
    ..style.display = 'none';
  web.document.body!.append(a);
  a.click();
  a.remove();
  Future.delayed(const Duration(seconds: 5), () => web.URL.revokeObjectURL(url));
}
