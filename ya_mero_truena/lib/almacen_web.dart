import 'package:web/web.dart' as web;

const _prefijo = 'ymt.';

String? leerWeb(String clave) => web.window.localStorage.getItem('$_prefijo$clave');

void escribirWeb(String clave, String valor) =>
    web.window.localStorage.setItem('$_prefijo$clave', valor);

void borrarWeb(String clave) =>
    web.window.localStorage.removeItem('$_prefijo$clave');
