import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../tema/componentes.dart';
import '../tema/tema.dart';

enum TipoAyuda { taller, motores, refacciones }

class _OpcionAyuda {
  final TipoAyuda tipo;
  final IconData icono;
  final Color color;
  final String titulo;
  final String texto;
  final String busqueda;
  const _OpcionAyuda(
      this.tipo, this.icono, this.color, this.titulo, this.texto, this.busqueda);
}

const _opciones = [
  _OpcionAyuda(
    TipoAyuda.taller,
    CupertinoIcons.wrench_fill,
    Color(0xFF007AFF),
    'Taller de reparación',
    'Arreglan ventiladores y otros aparatos de la casa.',
    'reparación de electrodomésticos',
  ),
  _OpcionAyuda(
    TipoAyuda.motores,
    CupertinoIcons.gear_alt_fill,
    Color(0xFFFF9500),
    'Especialista en motores',
    'Embobinado y cambio de rodamientos. Lo mejor si falla el motor o el rodamiento.',
    'embobinado de motores eléctricos',
  ),
  _OpcionAyuda(
    TipoAyuda.refacciones,
    CupertinoIcons.cart_fill,
    Color(0xFF34C759),
    'Comprar la pieza',
    'Refaccionarias eléctricas: capacitores, bujes, aspas y aceite.',
    'refaccionaria eléctrica',
  ),
];

typedef Coordenadas = ({double lat, double lng});

Uri urlMaps(String busqueda, {Coordenadas? cerca}) {
  if (cerca == null) {
    return Uri.https('www.google.com', '/maps/search/', {
      'api': '1',
      'query': '$busqueda cerca de mí',
    });
  }
  final lat = cerca.lat.toStringAsFixed(2);
  final lng = cerca.lng.toStringAsFixed(2);
  return Uri.https('www.google.com', '/maps/search/$busqueda/@$lat,$lng,13z');
}

Future<Coordenadas?> ubicacionAproximada() async {
  try {
    if (!await Geolocator.isLocationServiceEnabled()) return null;
    var permiso = await Geolocator.checkPermission();
    if (permiso == LocationPermission.denied) {
      permiso = await Geolocator.requestPermission();
    }
    if (permiso == LocationPermission.denied ||
        permiso == LocationPermission.deniedForever) {
      return null;
    }
    Position? p;
    try {
      p = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 8),
        ),
      );
    } catch (_) {
      if (!kIsWeb) p = await Geolocator.getLastKnownPosition();
    }
    return p == null ? null : (lat: p.latitude, lng: p.longitude);
  } catch (_) {
    return null;
  }
}

TipoAyuda ayudaRecomendada({String? falla, List<String> sintomas = const []}) {
  final f = (falla ?? '').toLowerCase();
  if (sintomas.contains('olor') || sintomas.contains('se calienta')) {
    return TipoAyuda.motores;
  }
  if (f.contains('rodamiento') || f.contains('desgaste')) {
    return TipoAyuda.motores;
  }
  if (sintomas.contains('ruido al arrancar') ||
      sintomas.contains('pierde velocidad')) {
    return TipoAyuda.refacciones;
  }
  return TipoAyuda.taller;
}

Future<void> mostrarBuscarAyuda(BuildContext context,
    {TipoAyuda recomendada = TipoAyuda.taller}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _HojaAyuda(recomendada: recomendada),
  );
}

class _HojaAyuda extends StatefulWidget {
  final TipoAyuda recomendada;
  const _HojaAyuda({required this.recomendada});

  @override
  State<_HojaAyuda> createState() => _HojaAyudaState();
}

class _HojaAyudaState extends State<_HojaAyuda> {
  String? _error;
  TipoAyuda? _buscando;

  Future<void> _abrir(_OpcionAyuda o) async {
    if (_buscando != null) return;
    setState(() {
      _buscando = o.tipo;
      _error = null;
    });
    final cerca = await ubicacionAproximada();
    if (!mounted) return;
    final ok = await launchUrl(urlMaps(o.busqueda, cerca: cerca),
            mode: LaunchMode.externalApplication)
        .catchError((_) => false);
    if (!mounted) return;
    setState(() => _buscando = null);
    if (ok) {
      Navigator.pop(context);
    } else {
      setState(() => _error =
          'No se pudo abrir Google Maps. Busca "${o.busqueda}" en tu app de mapas.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final orden = [
      ..._opciones.where((o) => o.tipo == widget.recomendada),
      ..._opciones.where((o) => o.tipo != widget.recomendada),
    ];
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Buscar ayuda cerca',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color: c.texto,
                  fontSize: 19,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.4)),
          const SizedBox(height: 4),
          Text(
            'Se abre Google Maps con negocios de tu ciudad (usa tu ubicación aproximada). Elige qué buscar:',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textoSecundario, fontSize: 13.5),
          ),
          const SizedBox(height: 14),
          Tarjeta(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (int i = 0; i < orden.length; i++) ...[
                  if (i > 0)
                    Padding(
                      padding: const EdgeInsets.only(left: 58),
                      child: Container(height: 0.5, color: c.separador),
                    ),
                  InkWell(
                    onTap: () => _abrir(orden[i]),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          IconoCuadro(icono: orden[i].icono, color: orden[i].color),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 4,
                                  crossAxisAlignment: WrapCrossAlignment.center,
                                  children: [
                                    Text(orden[i].titulo,
                                        style: TextStyle(
                                            color: c.texto,
                                            fontSize: 16,
                                            fontWeight: FontWeight.w600)),
                                    if (i == 0)
                                      Pildora('Recomendado', color: c.exito),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(orden[i].texto,
                                    style: TextStyle(
                                        color: c.textoSecundario,
                                        fontSize: 13.5,
                                        height: 1.35)),
                              ],
                            ),
                          ),
                          const SizedBox(width: 6),
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: _buscando == orden[i].tipo
                                ? const SizedBox(
                                    width: 19,
                                    height: 19,
                                    child: CupertinoActivityIndicator(),
                                  )
                                : Icon(CupertinoIcons.map,
                                    size: 19, color: c.acento),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: c.peligro, fontSize: 13.5)),
          ],
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(CupertinoIcons.info_circle,
                  size: 16, color: c.textoTerciario),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  'Son negocios de Google Maps: YaMeroTruena no los conoce ni los garantiza. Fíjate en sus reseñas y pide el precio antes de dejarlo.',
                  style: TextStyle(
                      color: c.textoTerciario, fontSize: 12.5, height: 1.35),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
