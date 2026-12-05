import 'dart:ui' as ui;

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import 'compartir_web_stub.dart' if (dart.library.js_interop) 'compartir_web.dart';
import 'graficas_resultado.dart';
import 'tema/componentes.dart';
import 'tema/tema.dart';

const urlApp = 'https://yamerotruena.westus2.cloudapp.azure.com/app';

class _Resumen {
  final String estado;
  final String titulo;
  final String? ventilador;
  final String fecha;
  final int confianza;
  final DatosDano? dano;
  final List<(String, int)> fallas;
  final List<String> queHacer;

  const _Resumen({
    required this.estado,
    required this.titulo,
    required this.ventilador,
    required this.fecha,
    required this.confianza,
    required this.dano,
    required this.fallas,
    required this.queHacer,
  });

  factory _Resumen.de(
    Map<String, dynamic>? datosAnalisis,
    Map<String, dynamic>? contexto,
    String? fechaIso,
  ) {
    final d = datosAnalisis?['diagnostico'];
    final diag = d is Map ? Map<String, dynamic>.from(d) : <String, dynamic>{};
    final estado = diag['estado']?.toString() ?? 'indeterminado';

    final fallas = <(String, int)>[
      if (diag['posiblesFallas'] is List)
        for (final f in (diag['posiblesFallas'] as List).whereType<Map>())
          (
            f['falla']?.toString() ?? 'Desconocida',
            (f['probabilidad'] as num?)?.round() ?? 0,
          ),
    ].where((f) => f.$2 > 0).toList()
      ..sort((a, b) => b.$2.compareTo(a.$2));

    const orden = {'alta': 0, 'media': 1, 'baja': 2};
    final detalladas = [
      if (diag['recomendacionesDetalladas'] is List)
        for (final r
            in (diag['recomendacionesDetalladas'] as List).whereType<Map>())
          if (r['categoria']?.toString().toLowerCase() != 'grabacion' &&
              (r['texto'] ?? r['accion'])?.toString().isNotEmpty == true)
            r,
    ]..sort((a, b) => (orden[a['prioridad']?.toString().toLowerCase()] ?? 1)
        .compareTo(orden[b['prioridad']?.toString().toLowerCase()] ?? 1));
    var queHacer = [
      for (final r in detalladas) (r['texto'] ?? r['accion']).toString(),
    ];
    if (queHacer.isEmpty && diag['recomendaciones'] is List) {
      queHacer = [
        for (final s in diag['recomendaciones'] as List)
          if (s.toString().isNotEmpty) s.toString(),
      ];
    }

    return _Resumen(
      estado: estado,
      titulo: diag['titulo']?.toString() ?? _etiqueta(estado),
      ventilador: contexto?['nombre']?.toString(),
      fecha: formatearFecha(fechaIso ?? DateTime.now().toIso8601String()),
      confianza: (diag['confianza'] as num?)?.round() ?? 0,
      dano: luzDeEstado(estado) != null ? danoDeAnalisis(datosAnalisis) : null,
      fallas: fallas.take(3).toList(),
      queHacer: queHacer.take(3).toList(),
    );
  }

  static String _etiqueta(String estado) => switch (estado) {
        'sano' => 'Sano',
        'falla_temprana' => 'Falla temprana',
        'falla_avanzada' => 'Falla avanzada',
        'indeterminado' => 'Resultado dudoso',
        'no_es_ventilador' => 'No parece un ventilador',
        'audio_invalido' => 'Audio no válido',
        _ => 'Sin diagnóstico',
      };

  String get _emoji => switch (luzDeEstado(estado)) {
        0 => '🟢',
        1 => '🟡',
        2 => '🔴',
        _ => '⚪',
      };

  String get texto {
    final b = StringBuffer()
      ..writeln('*YaMeroTruena · Diagnóstico de ventilador*');
    if (ventilador != null) b.writeln('Ventilador: $ventilador');
    b
      ..writeln('Fecha: $fecha')
      ..writeln()
      ..writeln('$_emoji *${_etiqueta(estado)}*'
          '${titulo != _etiqueta(estado) ? ': $titulo' : ''}');
    if (dano != null) b.writeln('Nivel de daño: ${dano!.valor.round()}/100');
    b.writeln('Confianza del análisis: $confianza%');
    if (fallas.isNotEmpty) {
      b
        ..writeln()
        ..writeln(estado == 'sano' ? 'Patrones detectados:' : 'Posibles fallas:');
      for (final f in fallas) {
        b.writeln('• ${f.$1}: ${f.$2}%');
      }
    }
    if (queHacer.isNotEmpty) {
      b
        ..writeln()
        ..writeln('Qué hacer:');
      for (final r in queHacer) {
        b.writeln('• $r');
      }
    }
    b
      ..writeln()
      ..write('Analiza tu ventilador gratis: $urlApp');
    return b.toString();
  }
}

Future<void> mostrarCompartirResultado(
  BuildContext context, {
  required Map<String, dynamic>? datosAnalisis,
  Map<String, dynamic>? contexto,
  String? fechaIso,
}) {
  final resumen = _Resumen.de(datosAnalisis, contexto, fechaIso);
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _HojaCompartir(resumen: resumen),
  );
}

class _HojaCompartir extends StatefulWidget {
  final _Resumen resumen;
  const _HojaCompartir({required this.resumen});

  @override
  State<_HojaCompartir> createState() => _HojaCompartirState();
}

class _HojaCompartirState extends State<_HojaCompartir> {
  final _llaveTarjeta = GlobalKey();
  bool _creandoImagen = false;

  String? _aviso;
  bool _avisoError = false;
  void _avisar(String texto, {bool error = false}) {
    if (!mounted) return;
    setState(() {
      _aviso = texto;
      _avisoError = error;
    });
  }

  Future<void> _whatsapp() async {
    final url = Uri.parse(
        'https://wa.me/?text=${Uri.encodeComponent(widget.resumen.texto)}');
    final ok = await launchUrl(url, mode: LaunchMode.externalApplication)
        .catchError((_) => false);
    if (!ok) _avisar('No se pudo abrir WhatsApp. Usa "Copiar texto".', error: true);
  }

  Future<void> _copiar() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.resumen.texto));
      _avisar('Resumen copiado. Pégalo en WhatsApp o donde quieras.');
    } catch (_) {
      _avisar('Tu navegador no dejó copiar. Usa "Enviar por WhatsApp".',
          error: true);
    }
  }

  Future<void> _imagen() async {
    setState(() {
      _creandoImagen = true;
      _aviso = null;
    });
    final caja = context.findRenderObject() as RenderBox?;
    try {
      final limite = _llaveTarjeta.currentContext?.findRenderObject()
          as RenderRepaintBoundary?;
      if (limite == null) throw Exception('sin tarjeta');
      final imagen = await limite.toImage(pixelRatio: 3);
      final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
      imagen.dispose();
      if (datos == null) throw Exception('sin bytes');
      final bytes = datos.buffer.asUint8List();
      const nombre = 'diagnostico_yamerotruena.png';

      if (kIsWeb && !puedeCompartirArchivos()) {
        descargarArchivo(bytes, nombre, 'image/png');
        _avisar('Imagen descargada. Adjúntala en WhatsApp Web o donde quieras.');
        return;
      }
      await SharePlus.instance.share(ShareParams(
        files: [XFile.fromData(bytes, mimeType: 'image/png', name: nombre)],
        fileNameOverrides: const [nombre],
        text: 'Diagnóstico de mi ventilador con YaMeroTruena: $urlApp',
        sharePositionOrigin: caja == null
            ? null
            : caja.localToGlobal(Offset.zero) & caja.size,
      ));
    } catch (e) {
      debugPrint('[YMT] No se pudo compartir la imagen: $e');
      _avisar('No se pudo compartir la imagen. Prueba con "Copiar texto".',
          error: true);
    } finally {
      if (mounted) setState(() => _creandoImagen = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return ConstrainedBox(
      constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.92),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text('Compartir resultado',
                style: TextStyle(
                    color: c.texto,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4)),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              'Mándaselo al técnico o a quien te vaya a ayudar a repararlo.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textoSecundario, fontSize: 13.5),
            ),
          ),
          const SizedBox(height: 12),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.12),
                      blurRadius: 16,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: RepaintBoundary(
                    key: _llaveTarjeta,
                    child: _TarjetaParaCompartir(resumen: widget.resumen),
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AnimatedSize(
                  duration: const Duration(milliseconds: 180),
                  child: _aviso == null
                      ? const SizedBox(width: double.infinity)
                      : Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: Row(
                            children: [
                              Icon(
                                _avisoError
                                    ? CupertinoIcons.exclamationmark_circle_fill
                                    : CupertinoIcons.checkmark_circle_fill,
                                size: 18,
                                color: _avisoError ? c.peligro : c.exito,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(_aviso!,
                                    style: TextStyle(
                                        color: c.texto, fontSize: 13.5)),
                              ),
                            ],
                          ),
                        ),
                ),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF25D366),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: _whatsapp,
                  icon: const Icon(CupertinoIcons.chat_bubble_text_fill, size: 20),
                  label: const Text('Enviar por WhatsApp'),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _creandoImagen ? null : _imagen,
                        icon: _creandoImagen
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CupertinoActivityIndicator(radius: 8))
                            : const Icon(CupertinoIcons.photo, size: 19),
                        label: const Text('Imagen'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _copiar,
                        icon: const Icon(CupertinoIcons.doc_on_doc, size: 19),
                        label: const Text('Copiar texto'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TarjetaParaCompartir extends StatelessWidget {
  final _Resumen resumen;
  const _TarjetaParaCompartir({required this.resumen});

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: construirTema(Brightness.light),
      child: Builder(builder: (context) {
        final c = AppColores.de(context);
        final r = resumen;
        final luz = luzDeEstado(r.estado);
        final ev = EstadoVisual.de(context, r.estado);
        final sub = TextStyle(
            color: c.textoSecundario, fontSize: 12.5, fontWeight: FontWeight.w600,
            letterSpacing: 0.3);

        return Container(
          width: 360,
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
          decoration: BoxDecoration(
            color: c.superficie,
            borderRadius: BorderRadius.circular(18),
          ),
          child: DefaultTextStyle(
            style: TextStyle(color: c.texto, fontSize: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const LogoApp(tamano: 34),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('YaMeroTruena',
                              style: TextStyle(
                                  color: c.texto,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700)),
                          Text('Diagnóstico de ventilador',
                              style: TextStyle(
                                  color: c.textoSecundario, fontSize: 12)),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Container(height: 0.5, color: c.separador),
                const SizedBox(height: 16),
                Center(
                  child: luz != null
                      ? Semaforo(luz: luz)
                      : IconoCirculo(icono: ev.icono, color: ev.color, tamano: 56),
                ),
                const SizedBox(height: 12),
                Center(
                  child: Text(
                    r.titulo,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        color: c.texto,
                        fontSize: 21,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.5),
                  ),
                ),
                const SizedBox(height: 4),
                Center(
                  child: Text(
                    [if (r.ventilador != null) r.ventilador!, r.fecha].join(' · '),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.textoSecundario, fontSize: 13),
                  ),
                ),
                if (r.dano != null) ...[
                  const SizedBox(height: 18),
                  Text('NIVEL DE DAÑO', style: sub),
                  const SizedBox(height: 8),
                  GraficaNivelDano(
                    valor: r.dano!.valor,
                    temprana: r.dano!.temprana,
                    avanzada: r.dano!.avanzada,
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                        child: Text('Confianza del análisis',
                            style: TextStyle(
                                color: c.textoSecundario, fontSize: 13.5))),
                    Text('${r.confianza}%',
                        style: const TextStyle(
                            fontSize: 15, fontWeight: FontWeight.w700)),
                  ],
                ),
                if (r.fallas.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text(
                      r.estado == 'sano'
                          ? 'PATRONES DETECTADOS'
                          : 'POSIBLES FALLAS',
                      style: sub),
                  const SizedBox(height: 6),
                  for (final f in r.fallas)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 9,
                            height: 9,
                            decoration: BoxDecoration(
                              color: ColoresSemaforo.deValor(
                                f.$2.toDouble(),
                                r.dano?.temprana ?? 42,
                                r.dano?.avanzada ?? 70,
                              ),
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(f.$1)),
                          Text('${f.$2}%',
                              style:
                                  const TextStyle(fontWeight: FontWeight.w600)),
                        ],
                      ),
                    ),
                ],
                if (r.queHacer.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  Text('QUÉ HACER', style: sub),
                  const SizedBox(height: 4),
                  for (final t in r.queHacer)
                    Padding(
                      padding: const EdgeInsets.only(top: 5),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: Icon(CupertinoIcons.checkmark_circle,
                                size: 16, color: c.acento),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                              child: Text(t,
                                  style: const TextStyle(
                                      fontSize: 13.5, height: 1.35))),
                        ],
                      ),
                    ),
                ],
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: c.acentoSuave,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text.rich(
                    TextSpan(children: [
                      TextSpan(
                          text: 'Analiza tu ventilador gratis\n',
                          style: TextStyle(
                              color: c.acento,
                              fontSize: 13,
                              fontWeight: FontWeight.w700)),
                      TextSpan(
                          text: urlApp.replaceFirst('https://', ''),
                          style: TextStyle(color: c.acento, fontSize: 11.5)),
                    ]),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        );
      }),
    );
  }
}
