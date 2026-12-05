import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/cupertino.dart';
import 'package:flutter/foundation.dart' show kIsWeb, debugPrint;
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:record/record.dart';

import 'audio_memoria.dart';
import 'formulario_contexto.dart';
import 'modelo_contexto.dart';
import 'monitor_en_vivo.dart';
import 'preferencias.dart';
import 'resultado_analisis.dart';
import 'servicio_avisos.dart';
import 'servicio_historial.dart';
import 'servicio_servidor.dart';
import 'tema/componentes.dart';
import 'tema/tema.dart';

enum _Fase { listo, iniciando, grabando, pausado, enviando, error }

class EscucharRuido extends StatefulWidget {
  const EscucharRuido({super.key});

  @override
  State<EscucharRuido> createState() => _EscucharRuidoState();
}

class _EscucharRuidoState extends State<EscucharRuido> {
  static const int _minimoSegundos = 3;
  static const int _maximoSegundos = 30;
  static const int _barras = 48;

  final AudioRecorder _grabador = AudioRecorder();
  StreamSubscription<Uint8List>? _sub;
  Timer? _reloj;
  AudioEnMemoria? _audio;
  MonitorEnVivo? _monitor;
  AvisoEnVivo? _aviso;
  int _ticks = 0;

  _Fase _fase = _Fase.listo;
  String? _error;
  bool _modoEstandar = false;
  double _segundos = 0;
  final List<double> _niveles = List<double>.filled(_barras, 0);

  List<ContextoVentilador> _ventiladores = [];

  @override
  void initState() {
    super.initState();
    ServicioHistorial.listarVentiladores().then((v) {
      if (mounted) setState(() => _ventiladores = v);
    });
  }

  @override
  void dispose() {
    _reloj?.cancel();
    _sub?.cancel();
    _grabador.dispose();
    _audio?.descartar();
    super.dispose();
  }

  Future<void> _iniciar() async {
    setState(() {
      _fase = _Fase.iniciando;
      _error = null;
      _segundos = 0;
      _niveles.fillRange(0, _barras, 0);
    });

    try {
      if (!await _grabador.hasPermission()) {
        _fallar(
          kIsWeb
              ? 'Permite el acceso al micrófono desde el candado de la barra de direcciones.'
              : 'Permite el acceso al micrófono en Ajustes › Aplicaciones › YaMeroTruena › Permisos.',
        );
        return;
      }

      final fs = Preferencias.calidadAudio.frecuenciaHz;
      Stream<Uint8List> flujo;
      try {
        flujo = await _grabador.startStream(
          RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: fs,
            numChannels: 1,
            autoGain: false,
            echoCancel: false,
            noiseSuppress: false,
          ),
        );
        _modoEstandar = false;
      } catch (e) {
        debugPrint('[YMT] Sin filtros no disponible: $e');
        flujo = await _grabador.startStream(
          RecordConfig(
            encoder: AudioEncoder.pcm16bits,
            sampleRate: fs,
            numChannels: 1,
          ),
        );
        _modoEstandar = true;
      }

      _audio?.descartar();
      final audio = AudioEnMemoria(fs);
      _audio = audio;
      final monitor = MonitorEnVivo(fs);
      _monitor = monitor;
      _aviso = monitor.aviso;
      _ticks = 0;
      _sub = flujo.listen((bloque) {
        audio.agregar(bloque);
        monitor.agregar(bloque);
        _empujarNivel(AudioEnMemoria.nivel(bloque));
      }, onError: (e) => debugPrint('[YMT] Error de audio: $e'));

      _reloj?.cancel();
      _reloj = Timer.periodic(const Duration(milliseconds: 100), (_) {
        if (!mounted || _fase != _Fase.grabando) return;
        final revisar = ++_ticks % 5 == 0;
        setState(() {
          _segundos = audio.segundos;
          if (revisar) _aviso = monitor.evaluar();
        });
        if (audio.segundos >= _maximoSegundos) _terminar();
      });

      if (mounted) setState(() => _fase = _Fase.grabando);
    } catch (e) {
      debugPrint('[YMT] Error al iniciar: $e');
      _fallar(
        'No se pudo usar el micrófono. Verifica que ninguna otra app lo esté usando.',
      );
    }
  }

  void _empujarNivel(double nivel) {
    if (!mounted || _fase != _Fase.grabando) return;
    setState(() {
      for (int i = 0; i < _barras - 1; i++) {
        _niveles[i] = _niveles[i + 1];
      }
      _niveles[_barras - 1] = _niveles[_barras - 2] * 0.3 + nivel * 0.7;
    });
  }

  void _fallar(String mensaje) {
    if (!mounted) return;
    setState(() {
      _fase = _Fase.error;
      _error = mensaje;
    });
  }

  Future<void> _pausarReanudar() async {
    try {
      if (_fase == _Fase.grabando) {
        await _grabador.pause();
        setState(() => _fase = _Fase.pausado);
      } else if (_fase == _Fase.pausado) {
        await _grabador.resume();
        _monitor?.reiniciar();
        setState(() {
          _aviso = _monitor?.aviso;
          _fase = _Fase.grabando;
        });
      }
    } catch (e) {
      if (mounted) mostrarMensaje(context, 'No se pudo pausar la grabación.');
    }
  }

  Future<void> _detenerGrabador() async {
    _reloj?.cancel();
    try {
      await _grabador.stop();
    } catch (_) {}
    await _sub?.cancel();
    _sub = null;
  }

  Future<void> _reiniciar() async {
    await _detenerGrabador();
    _audio?.descartar();
    _audio = null;
    _monitor = null;
    if (!mounted) return;
    setState(() {
      _aviso = null;
      _fase = _Fase.listo;
      _segundos = 0;
      _niveles.fillRange(0, _barras, 0);
    });
  }

  Future<void> _terminar() async {
    if (_fase != _Fase.grabando && _fase != _Fase.pausado) return;
    final audio = _audio;
    if (audio == null) return;
    if (audio.segundos < _minimoSegundos) {
      mostrarMensaje(
        context,
        'Graba al menos $_minimoSegundos segundos para un análisis confiable.',
      );
      return;
    }
    await _detenerGrabador();
    if (!mounted) return;
    setState(() {
      _fase = _Fase.pausado;
      _segundos = audio.segundos;
    });

    final respuesta = await mostrarFormularioContexto(
      context,
      ventiladores: _ventiladores,
    );
    if (!mounted) return;
    if (respuesta == null) {
      setState(() => _fase = _Fase.pausado);
      return;
    }
    await _enviar(audio, respuesta.contexto);
  }

  Future<void> _enviar(
    AudioEnMemoria audio,
    ContextoVentilador? contexto,
  ) async {
    setState(() => _fase = _Fase.enviando);

    final previo = contexto == null
        ? null
        : await ServicioHistorial.ultimoAnalisisDe(contexto.ventiladorId);

    String? mensajeError;
    bool errorDeConexion = false;
    Map<String, dynamic>? datos;

    try {
      final peticion = http.MultipartRequest(
        'POST',
        Uri.parse(ServicioServidor.urlAnalizar),
      );
      if (contexto != null) {
        peticion.fields['contexto'] = contexto.toJsonBackendString();
      }
      peticion.files.add(
        http.MultipartFile.fromBytes(
          'audio',
          audio.comoWav(),
          filename: 'grabacion.wav',
        ),
      );

      final r = await peticion.send().timeout(const Duration(seconds: 30));
      final cuerpo = await r.stream.bytesToString();
      final json = jsonDecode(cuerpo);
      final mapa = json is Map ? Map<String, dynamic>.from(json) : null;

      if (r.statusCode == 200 &&
          mapa != null &&
          mapa['valido'] != false &&
          mapa['diagnostico'] is Map) {
        datos = mapa;
      } else {
        mensajeError =
            _limpiar(mapa?['mensaje']?.toString()) ??
            'El servidor respondió con un error (${r.statusCode}).';
      }
    } on TimeoutException {
      mensajeError = 'El servidor tardó demasiado en responder.';
      errorDeConexion = true;
    } catch (e) {
      debugPrint('[YMT] Error de envío: $e');
      mensajeError = 'No se pudo conectar con el servidor de análisis.';
      errorDeConexion = true;
    }

    if (!mounted) return;

    if (datos != null) {
      audio.descartar();
      _audio = null;
      if (contexto != null) await ServicioHistorial.guardarVentilador(contexto);
      final registro = await ServicioHistorial.guardarAnalisisDesdeRespuesta(
        datosAnalisis: datos,
        contexto: contexto,
      );
      unawaited(ServicioAvisos.pedirPermisoUnaVez());
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        CupertinoPageRoute(
          builder: (_) => ResultadoAnalisisScreen(
            datosAnalisis: datos,
            contextoVentilador: contexto,
            analisisPrevio: previo,
            grabacionEstandar: _modoEstandar,
            fechaIsoRegistro: registro['fechaIso']?.toString(),
          ),
        ),
      );
      return;
    }

    setState(() => _fase = _Fase.pausado);
    await _mostrarErrorEnvio(mensajeError!, errorDeConexion, audio, contexto);
  }

  String? _limpiar(String? m) {
    if (m == null || m.trim().isEmpty) return null;
    return m.replaceAll(RegExp(r'[❌⚠✅📋🔊📈]'), '').trim();
  }

  Future<void> _mostrarErrorEnvio(
    String mensaje,
    bool conexion,
    AudioEnMemoria audio,
    ContextoVentilador? contexto,
  ) async {
    final accion = await showCupertinoDialog<String>(
      context: context,
      builder: (ctx) => CupertinoAlertDialog(
        title: Text(
          conexion ? 'Sin conexión al servidor' : 'No se pudo analizar',
        ),
        content: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            conexion
                ? '$mensaje\n\nRevisa tu conexión a internet (Wi-Fi o datos) e intenta de nuevo. El audio sigue en memoria, no necesitas volver a grabar.'
                : mensaje,
          ),
        ),
        actions: [
          CupertinoDialogAction(
            isDefaultAction: true,
            onPressed: () => Navigator.pop(ctx, 'reintentar'),
            child: const Text('Reintentar envío'),
          ),
          CupertinoDialogAction(
            isDestructiveAction: true,
            onPressed: () => Navigator.pop(ctx, 'descartar'),
            child: const Text('Grabar de nuevo'),
          ),
        ],
      ),
    );
    if (!mounted) return;
    switch (accion) {
      case 'reintentar':
        await _enviar(audio, contexto);
      case 'descartar':
        await _reiniciar();
    }
  }

  Future<void> _cerrar() async {
    final hayGrabacion =
        (_audio?.segundos ?? 0) > 0 &&
        _fase != _Fase.listo &&
        _fase != _Fase.error;
    if (hayGrabacion) {
      final ok = await confirmar(
        context,
        titulo: '¿Descartar grabación?',
        mensaje: 'El audio se borrará y no se analizará.',
        textoConfirmar: 'Descartar',
        destructivo: true,
      );
      if (!ok || !mounted) return;
    }
    await _detenerGrabador();
    _audio?.descartar();
    if (mounted) Navigator.pop(context);
  }

  String get _reloj2 {
    final s = _segundos.floor();
    return '${(s ~/ 60).toString().padLeft(2, '0')}:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final grabando = _fase == _Fase.grabando;
    final pausado = _fase == _Fase.pausado;
    final activo = grabando || pausado;
    final suficiente = _segundos >= _minimoSegundos;

    final String estado = switch (_fase) {
      _Fase.listo => 'Toca el botón para empezar',
      _Fase.iniciando => 'Preparando micrófono…',
      _Fase.grabando =>
        suficiente
            ? 'Grabando · puedes terminar cuando quieras'
            : 'Grabando · mantén el teléfono quieto',
      _Fase.pausado => suficiente ? 'En pausa' : 'En pausa · faltan segundos',
      _Fase.enviando => 'Analizando el sonido…',
      _Fase.error => 'Micrófono no disponible',
    };

    return PopScope(
      canPop: !activo && _fase != _Fase.enviando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _fase != _Fase.enviando) _cerrar();
      },
      child: Scaffold(
        backgroundColor: c.fondo,
        appBar: CupertinoNavigationBar(
          backgroundColor: c.fondo,
          border: null,
          transitionBetweenRoutes: false,
          automaticallyImplyLeading: false,
          leading: CupertinoButton(
            padding: EdgeInsets.zero,
            onPressed: _fase == _Fase.enviando ? null : _cerrar,
            child: const Text('Cancelar'),
          ),
          middle: const Text('Escuchar ruido'),
        ),
        body: SafeArea(
          child: Column(
            children: [
              const Spacer(flex: 2),
              Text(
                _reloj2,
                style: TextStyle(
                  color: c.texto,
                  fontSize: 64,
                  fontWeight: FontWeight.w300,
                  letterSpacing: -1,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                estado,
                textAlign: TextAlign.center,
                style: TextStyle(color: c.textoSecundario, fontSize: 15),
              ),
              const SizedBox(height: 28),
              _Onda(
                niveles: _niveles,
                color: grabando ? c.acento : c.textoTerciario,
              ),
              const SizedBox(height: 18),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 40),
                child: Column(
                  children: [
                    BarraProgreso(
                      valor: _segundos / _maximoSegundos,
                      color: suficiente ? c.exito : c.acento,
                      alto: 4,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          suficiente
                              ? 'Listo para analizar'
                              : 'Mínimo $_minimoSegundos s',
                          style: TextStyle(
                            color: suficiente ? c.exito : c.textoSecundario,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                        Text(
                          'Máx. $_maximoSegundos s',
                          style: TextStyle(
                            color: c.textoTerciario,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (_modoEstandar && activo)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Text(
                    'Grabando en modo estándar (con filtros del sistema)',
                    style: TextStyle(color: c.advertencia, fontSize: 12.5),
                  ),
                ),
              if (activo) const SizedBox(height: 18),
              if (activo)
                SizedBox(
                  height: 74,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: AnimatedSwitcher(
                      duration: const Duration(milliseconds: 250),
                      child: grabando && _aviso != null
                          ? _TarjetaAviso(
                              key: ValueKey(_aviso!.tipo),
                              aviso: _aviso!,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
              const Spacer(flex: 2),
              if (_fase == _Fase.error)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Aviso(
                    icono: CupertinoIcons.mic_slash_fill,
                    color: c.peligro,
                    texto: _error ?? '',
                  ),
                ),
              _controles(c, grabando, pausado, suficiente),
              const SizedBox(height: 28),
              if (!activo && _fase != _Fase.enviando)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                  child: _Consejos(),
                ),
              if (_fase == _Fase.enviando)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Text(
                    'El audio se procesa en memoria y se borra al terminar.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: c.textoSecundario, fontSize: 13),
                  ),
                ),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _controles(
    AppColores c,
    bool grabando,
    bool pausado,
    bool suficiente,
  ) {
    if (_fase == _Fase.enviando || _fase == _Fase.iniciando) {
      return const SizedBox(
        height: 84,
        child: Center(child: CupertinoActivityIndicator(radius: 16)),
      );
    }
    if (_fase == _Fase.listo || _fase == _Fase.error) {
      return _BotonGrabar(
        etiqueta: _fase == _Fase.error ? 'Reintentar' : 'Grabar',
        onTap: _iniciar,
        detener: false,
      );
    }
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        _BotonRedondo(
          icono: CupertinoIcons.arrow_counterclockwise,
          etiqueta: 'Reiniciar',
          onTap: _reiniciar,
        ),
        const SizedBox(width: 28),
        _BotonGrabar(
          etiqueta: suficiente ? 'Analizar' : 'Terminar',
          onTap: _terminar,
          detener: true,
          habilitado: suficiente,
        ),
        const SizedBox(width: 28),
        _BotonRedondo(
          icono: grabando
              ? CupertinoIcons.pause_fill
              : CupertinoIcons.play_fill,
          etiqueta: grabando ? 'Pausar' : 'Seguir',
          onTap: _pausarReanudar,
          habilitado: _sub != null,
        ),
      ],
    );
  }
}

class _BotonGrabar extends StatelessWidget {
  final String etiqueta;
  final VoidCallback onTap;
  final bool detener;
  final bool habilitado;

  const _BotonGrabar({
    required this.etiqueta,
    required this.onTap,
    required this.detener,
    this.habilitado = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    const rojo = Color(0xFFFF3B30);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            width: 84,
            height: 84,
            padding: const EdgeInsets.all(5),
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: c.textoTerciario, width: 3),
            ),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: EdgeInsets.all(detener ? 16 : 0),
              decoration: BoxDecoration(
                color: detener && !habilitado
                    ? rojo.withValues(alpha: 0.4)
                    : rojo,
                borderRadius: BorderRadius.circular(detener ? 8 : 40),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          etiqueta,
          style: TextStyle(
            color: c.texto,
            fontSize: 13,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}

class _BotonRedondo extends StatelessWidget {
  final IconData icono;
  final String etiqueta;
  final VoidCallback onTap;
  final bool habilitado;

  const _BotonRedondo({
    required this.icono,
    required this.etiqueta,
    required this.onTap,
    this.habilitado = true,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Opacity(
      opacity: habilitado ? 1 : 0.35,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: habilitado ? onTap : null,
            child: Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: c.superficie,
                shape: BoxShape.circle,
              ),
              child: Icon(icono, color: c.texto, size: 22),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            etiqueta,
            style: TextStyle(color: c.textoSecundario, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _Onda extends StatelessWidget {
  final List<double> niveles;
  final Color color;
  const _Onda({required this.niveles, required this.color});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 96,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            for (final n in niveles)
              AnimatedContainer(
                duration: const Duration(milliseconds: 90),
                width: 3,
                height: 4 + n * 88,
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _TarjetaAviso extends StatelessWidget {
  final AvisoEnVivo aviso;
  const _TarjetaAviso({super.key, required this.aviso});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final color = switch (aviso.nivel) {
      NivelAviso.bien => c.exito,
      NivelAviso.atencion => c.advertencia,
      NivelAviso.problema => c.peligro,
      NivelAviso.neutral => c.acento,
    };
    final icono = switch (aviso.tipo) {
      TipoAviso.escuchando => CupertinoIcons.ear,
      TipoAviso.bien => CupertinoIcons.checkmark_circle_fill,
      TipoAviso.saturado => CupertinoIcons.speaker_3_fill,
      TipoAviso.silencio => CupertinoIcons.speaker_slash_fill,
      TipoAviso.lejos => CupertinoIcons.arrow_left_right,
      TipoAviso.viento => CupertinoIcons.wind,
      TipoAviso.voces => CupertinoIcons.person_2_fill,
      TipoAviso.musica => CupertinoIcons.music_note_2,
      TipoAviso.ruidoFondo => CupertinoIcons.waveform_path,
      TipoAviso.noVentilador => CupertinoIcons.question_circle_fill,
    };
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: c.tenue(color),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(icono, color: color, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  aviso.titulo,
                  style: TextStyle(
                    color: c.texto,
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  aviso.texto,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: c.textoSecundario,
                    fontSize: 13,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Consejos extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    Widget fila(IconData i, String t) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(i, size: 18, color: c.acento),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              t,
              style: TextStyle(color: c.textoSecundario, fontSize: 14),
            ),
          ),
        ],
      ),
    );
    return Column(
      children: [
        fila(
          CupertinoIcons.arrow_left_right,
          'Acerca el teléfono a 5–15 cm del motor',
        ),
        fila(
          CupertinoIcons.speaker_slash,
          'Graba en silencio, sin música ni voces',
        ),
        fila(CupertinoIcons.timer, 'Entre 5 y 10 segundos es ideal'),
      ],
    );
  }
}
