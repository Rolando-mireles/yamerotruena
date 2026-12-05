import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'avatar.dart';
import 'pantallas/bienvenida/bienvenida.dart';
import 'pantallas/inicio_sesion/recuperar_contrasena.dart';
import 'preferencias.dart';
import 'servicio_avisos.dart';
import 'servicio_historial.dart';
import 'servicio_sesion.dart';
import 'tema/componentes.dart';
import 'tema/tema.dart';

void _abrir(BuildContext context, Widget pantalla) =>
    Navigator.push(context, CupertinoPageRoute(builder: (_) => pantalla));

Widget _interruptor(AppColores c, bool valor, ValueChanged<bool>? cambio) =>
    CupertinoSwitch(
      value: valor,
      activeTrackColor: c.exito,
      onChanged: cambio,
    );

class NotificacionesScreen extends StatefulWidget {
  const NotificacionesScreen({super.key});

  @override
  State<NotificacionesScreen> createState() => _NotificacionesScreenState();
}

class _NotificacionesScreenState extends State<NotificacionesScreen>
    with WidgetsBindingObserver {
  bool? _permitidas;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _revisarPermiso();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _revisarPermiso();
  }

  Future<void> _revisarPermiso() async {
    if (!ServicioAvisos.disponibles) return;
    final p = await ServicioAvisos.permitidas();
    if (mounted) setState(() => _permitidas = p);
  }

  Future<void> _cambiar(void Function() f, {bool encendiendo = false}) async {
    setState(f);
    await Preferencias.guardar();
    if (encendiendo) {
      await ServicioAvisos.pedirPermiso();
      await _revisarPermiso();
    }
    await ServicioAvisos.reprogramar();
  }

  Future<void> _probar() async {
    final ok = await ServicioAvisos.probar();
    await _revisarPermiso();
    if (!mounted) return;
    mostrarMensaje(
      context,
      ok
          ? 'Listo: revisa la barra de notificaciones.'
          : 'Android no deja mostrar avisos. Actívalos en Ajustes › Aplicaciones › YaMeroTruena › Notificaciones.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final activos = Preferencias.avisosActivos;
    final disponibles = ServicioAvisos.disponibles;
    return PaginaIOS(
      titulo: 'Avisos',
      tituloAnterior: 'Perfil',
      hijos: [
        if (!disponibles)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Aviso(
              icono: CupertinoIcons.device_phone_portrait,
              texto:
                  'Los avisos llegan en la app de Android. En la versión web no se pueden programar.',
              color: Color(0xFF007AFF),
            ),
          )
        else if (activos && _permitidas == false)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Aviso(
              icono: CupertinoIcons.bell_slash_fill,
              texto:
                  'Android tiene bloqueadas las notificaciones de YaMeroTruena. Actívalas en Ajustes › Aplicaciones › YaMeroTruena › Notificaciones.',
              color: Color(0xFFFF9500),
            ),
          ),
        GrupoLista(
          pie:
              'Los avisos se programan en tu teléfono: llegan aunque la app esté cerrada y no gastan datos.',
          hijos: [
            FilaLista(
              icono: CupertinoIcons.bell_fill,
              colorIcono: const Color(0xFFFF3B30),
              titulo: 'Permitir avisos',
              trailing: _interruptor(
                c,
                activos,
                disponibles
                    ? (v) => _cambiar(() => Preferencias.avisosActivos = v,
                        encendiendo: v)
                    : null,
              ),
            ),
          ],
        ),
        AnimatedOpacity(
          duration: const Duration(milliseconds: 200),
          opacity: activos && disponibles ? 1 : 0.45,
          child: GrupoLista(
            titulo: 'Qué quieres recibir',
            hijos: [
              FilaLista(
                icono: CupertinoIcons.calendar,
                colorIcono: const Color(0xFF007AFF),
                titulo: 'Recordatorio de revisión',
                subtitulo: 'Un mes después de tu último análisis',
                trailing: _interruptor(
                    c,
                    Preferencias.avisoMantenimiento,
                    activos && disponibles
                        ? (v) => _cambiar(
                            () => Preferencias.avisoMantenimiento = v)
                        : null),
              ),
              FilaLista(
                icono: CupertinoIcons.exclamationmark_triangle_fill,
                colorIcono: const Color(0xFFFF9500),
                titulo: 'Seguimiento de fallas',
                subtitulo:
                    'Si un ventilador salió con falla, te recuerda volver a revisarlo (2 o 7 días)',
                trailing: _interruptor(
                    c,
                    Preferencias.avisoFallas,
                    activos && disponibles
                        ? (v) => _cambiar(() => Preferencias.avisoFallas = v)
                        : null),
              ),
              FilaLista(
                icono: CupertinoIcons.lightbulb_fill,
                colorIcono: const Color(0xFFE0A100),
                titulo: 'Consejos de cuidado',
                subtitulo: 'Un consejo a la semana',
                trailing: _interruptor(
                    c,
                    Preferencias.avisoConsejos,
                    activos && disponibles
                        ? (v) => _cambiar(() => Preferencias.avisoConsejos = v)
                        : null),
              ),
            ],
          ),
        ),
        if (disponibles)
          GrupoLista(
            hijos: [
              FilaLista(
                icono: CupertinoIcons.paperplane_fill,
                colorIcono: const Color(0xFF34C759),
                titulo: 'Enviar un aviso de prueba',
                onTap: _probar,
              ),
            ],
          ),
      ],
    );
  }
}

class ConfiguracionScreen extends StatefulWidget {
  final String tituloAnterior;
  const ConfiguracionScreen({super.key, this.tituloAnterior = 'Perfil'});

  @override
  State<ConfiguracionScreen> createState() => _ConfiguracionScreenState();
}

class _ConfiguracionScreenState extends State<ConfiguracionScreen> {
  int _guardados = 0;

  @override
  void initState() {
    super.initState();
    _contar();
  }

  Future<void> _contar() async {
    final h = await ServicioHistorial.cargarHistorial();
    if (mounted) setState(() => _guardados = h.length);
  }

  Future<void> _tema() async {
    final m = await elegirOpcion<ThemeMode>(
      context,
      titulo: 'Apariencia',
      opciones: [
        for (final m in [ThemeMode.system, ThemeMode.light, ThemeMode.dark])
          (m, ControladorTema.etiqueta(m)),
      ],
      actual: ControladorTema.modo.value,
    );
    if (m != null) {
      await ControladorTema.cambiar(m);
      if (mounted) setState(() {});
    }
  }

  Future<void> _calidad() async {
    final q = await elegirOpcion<CalidadAudio>(
      context,
      titulo: 'Calidad de grabación',
      mensaje: 'Una calidad mayor capta más detalle, pero el archivo pesa más.',
      opciones: [
        for (final q in CalidadAudio.values) (q, '${q.etiqueta} · ${q.descripcion}'),
      ],
      actual: Preferencias.calidadAudio,
    );
    if (q != null) {
      setState(() => Preferencias.calidadAudio = q);
      await Preferencias.guardar();
    }
  }

  Future<void> _borrarHistorial() async {
    final ok = await confirmar(
      context,
      titulo: '¿Borrar todo el historial?',
      mensaje:
          'Se eliminarán $_guardados análisis y tus ventiladores guardados. No se puede deshacer.',
      textoConfirmar: 'Borrar',
      destructivo: true,
    );
    if (!ok) return;
    try {
      await ServicioHistorial.borrarTodo();
      await _contar();
      if (mounted) mostrarMensaje(context, 'Historial borrado');
    } catch (e) {
      if (mounted) mostrarMensaje(context, 'No se pudo borrar: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final u = ServicioSesion.usuario.value;
    return PaginaIOS(
      titulo: 'Configuración',
      tituloAnterior: widget.tituloAnterior,
      hijos: [
        GrupoLista(
          titulo: 'Cuenta',
          hijos: [
            FilaLista(
              icono: CupertinoIcons.person_fill,
              colorIcono: c.acento,
              titulo: 'Editar perfil',
              valor: u?.nombre,
              onTap: () async {
                await Navigator.push(context,
                    CupertinoPageRoute(builder: (_) => const EditarPerfilScreen()));
                if (mounted) setState(() {});
              },
            ),
            FilaLista(
              icono: CupertinoIcons.envelope_fill,
              colorIcono: const Color(0xFF007AFF),
              titulo: 'Correo',
              valor: u?.correo,
            ),
            if (u?.tieneContrasena ?? true)
              FilaLista(
                icono: CupertinoIcons.lock_fill,
                colorIcono: const Color(0xFF8E8E93),
                titulo: 'Cambiar contraseña',
                onTap: () => _abrir(context, const CambiarContrasenaScreen()),
              )
            else
              FilaLista(
                icono: CupertinoIcons.lock_fill,
                colorIcono: const Color(0xFF8E8E93),
                titulo: 'Crear contraseña',
                onTap: () => _abrir(
                  context,
                  RecuperarContrasenaScreen(correoInicial: u?.correo ?? ''),
                ),
              ),
          ],
        ),
        GrupoLista(
          titulo: 'Aplicación',
          hijos: [
            FilaLista(
              icono: CupertinoIcons.circle_lefthalf_fill,
              colorIcono: const Color(0xFF5856D6),
              titulo: 'Apariencia',
              valor: ControladorTema.etiqueta(ControladorTema.modo.value),
              onTap: _tema,
            ),
            FilaLista(
              icono: CupertinoIcons.waveform,
              colorIcono: const Color(0xFFFF2D55),
              titulo: 'Calidad de grabación',
              valor: Preferencias.calidadAudio.etiqueta,
              onTap: _calidad,
            ),
          ],
        ),
        GrupoLista(
          titulo: 'Datos',
          pie:
              'Los audios nunca se guardan: se analizan en memoria y se borran al terminar. Solo se guarda el resultado.',
          hijos: [
            FilaLista(
              icono: CupertinoIcons.tray_full_fill,
              colorIcono: const Color(0xFF8E8E93),
              titulo: 'Análisis guardados',
              valor: '$_guardados',
            ),
            FilaLista(
              icono: CupertinoIcons.trash_fill,
              titulo: 'Borrar historial',
              destructivo: true,
              mostrarFlecha: false,
              onTap: _guardados == 0 ? null : _borrarHistorial,
            ),
          ],
        ),
        GrupoLista(
          titulo: 'Legal',
          hijos: [
            FilaLista(
              icono: CupertinoIcons.hand_raised_fill,
              colorIcono: const Color(0xFF007AFF),
              titulo: 'Aviso de privacidad',
              onTap: () => _abrir(context, const TextoLegalScreen.privacidad()),
            ),
            FilaLista(
              icono: CupertinoIcons.doc_text_fill,
              colorIcono: const Color(0xFF8E8E93),
              titulo: 'Términos de uso',
              onTap: () => _abrir(context, const TextoLegalScreen.terminos()),
            ),
          ],
        ),
      ],
    );
  }
}

class EditarPerfilScreen extends StatefulWidget {
  const EditarPerfilScreen({super.key});

  @override
  State<EditarPerfilScreen> createState() => _EditarPerfilScreenState();
}

class _EditarPerfilScreenState extends State<EditarPerfilScreen> {
  late final _nombre =
      TextEditingController(text: ServicioSesion.usuario.value?.nombre ?? '');
  String? _error;

  @override
  void dispose() {
    _nombre.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    final e = ServicioSesion.validarNombre(_nombre.text);
    if (e != null) {
      setState(() => _error = e);
      return;
    }
    await ServicioSesion.actualizarPerfil(nombre: _nombre.text);
    if (!mounted) return;
    mostrarMensaje(context, 'Perfil actualizado');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final u = ServicioSesion.usuario.value;
    return PaginaIOS(
      titulo: 'Editar perfil',
      tituloAnterior: 'Atrás',
      tituloGrande: false,
      accion: CupertinoButton(
        padding: EdgeInsets.zero,
        onPressed: _guardar,
        child: const Text('Guardar', style: TextStyle(fontWeight: FontWeight.w600)),
      ),
      hijos: [
        const SizedBox(height: 20),
        Center(
          child: ValueListenableBuilder(
            valueListenable: _nombre,
            builder: (context, v, _) => AvatarUsuario(
              tamano: 96,
              iniciales: Usuario(nombre: v.text, correo: '', creado: DateTime.now())
                  .iniciales,
            ),
          ),
        ),
        const SizedBox(height: 20),
        const _SelectorAvatar(),
        const SizedBox(height: 24),
        GrupoLista(
          sangriaSeparador: 16,
          pie: _error ?? 'Así te saludaremos en la app.',
          hijos: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  SizedBox(
                    width: 80,
                    child: Text('Nombre',
                        style: TextStyle(color: c.texto, fontSize: 16)),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _nombre,
                      textCapitalization: TextCapitalization.words,
                      onSubmitted: (_) => _guardar(),
                      onChanged: (_) {
                        if (_error != null) setState(() => _error = null);
                      },
                      decoration: const InputDecoration(
                        hintText: 'Tu nombre',
                        filled: false,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            FilaLista(titulo: 'Correo', valor: u?.correo ?? ''),
          ],
        ),
      ],
    );
  }
}

class _SelectorAvatar extends StatelessWidget {
  const _SelectorAvatar();

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 0, 16, 8),
          child: Text(
            'FOTO DE PERFIL',
            style: TextStyle(
              color: c.textoSecundario,
              fontSize: 13,
              letterSpacing: 0.2,
            ),
          ),
        ),
        Container(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: c.superficie,
            borderRadius: BorderRadius.circular(12),
          ),
          child: ValueListenableBuilder<String?>(
            valueListenable: ServicioAvatar.elegido,
            builder: (context, elegido, _) => LayoutBuilder(
              builder: (context, caja) {
                const porFila = 5;
                const espacio = 10.0;
                final lado = (caja.maxWidth - espacio * (porFila - 1)) / porFila;
                Widget opcion(AnimalAvatar? a) {
                  final activo = elegido == a?.id;
                  return Semantics(
                    button: true,
                    selected: activo,
                    label: a?.nombre ?? 'Iniciales',
                    child: GestureDetector(
                      onTap: () => ServicioAvatar.elegir(a?.id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: lado,
                        height: lado,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: activo ? c.acento : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: AvatarUsuario(
                          tamano: lado - 11,
                          animal: a,
                          usarElegido: false,
                        ),
                      ),
                    ),
                  );
                }

                return Wrap(
                  spacing: espacio,
                  runSpacing: espacio,
                  children: [
                    opcion(null),
                    for (final a in animalesAvatar) opcion(a),
                  ],
                );
              },
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 8, 16, 0),
          child: Text(
            'Toca un animal para usarlo como tu foto. Se guarda al instante.',
            style: TextStyle(color: c.textoSecundario, fontSize: 13),
          ),
        ),
      ],
    );
  }
}

class CambiarContrasenaScreen extends StatefulWidget {
  const CambiarContrasenaScreen({super.key});

  @override
  State<CambiarContrasenaScreen> createState() =>
      _CambiarContrasenaScreenState();
}

class _CambiarContrasenaScreenState extends State<CambiarContrasenaScreen> {
  final _actual = TextEditingController();
  final _nueva = TextEditingController();
  final _repetir = TextEditingController();
  bool _guardando = false;

  @override
  void dispose() {
    _actual.dispose();
    _nueva.dispose();
    _repetir.dispose();
    super.dispose();
  }

  Future<void> _guardar() async {
    if (_nueva.text != _repetir.text) {
      mostrarMensaje(context, 'Las contraseñas nuevas no coinciden');
      return;
    }
    setState(() => _guardando = true);
    try {
      await ServicioSesion.cambiarContrasena(
          actual: _actual.text, nueva: _nueva.text);
      if (!mounted) return;
      mostrarMensaje(context, 'Contraseña actualizada');
      Navigator.pop(context);
    } on ErrorSesion catch (e) {
      if (mounted) mostrarMensaje(context, e.mensaje);
    } finally {
      if (mounted) setState(() => _guardando = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    Widget campo(String etiqueta, TextEditingController ctrl, String pista) =>
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              SizedBox(
                width: 96,
                child: Text(etiqueta, style: TextStyle(color: c.texto, fontSize: 16)),
              ),
              Expanded(
                child: TextField(
                  controller: ctrl,
                  obscureText: true,
                  decoration: InputDecoration(
                    hintText: pista,
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],
          ),
        );

    return PaginaIOS(
      titulo: 'Contraseña',
      tituloAnterior: 'Configuración',
      tituloGrande: false,
      accion: _guardando
          ? const CupertinoActivityIndicator()
          : CupertinoButton(
              padding: EdgeInsets.zero,
              onPressed: _guardar,
              child: const Text('Guardar',
                  style: TextStyle(fontWeight: FontWeight.w600)),
            ),
      hijos: [
        const SizedBox(height: 20),
        GrupoLista(
          sangriaSeparador: 16,
          hijos: [campo('Actual', _actual, 'Requerida')],
        ),
        GrupoLista(
          sangriaSeparador: 16,
          pie: 'Usa al menos 6 caracteres.',
          hijos: [
            campo('Nueva', _nueva, 'Mín. 6 caracteres'),
            campo('Confirmar', _repetir, 'Repite la nueva'),
          ],
        ),
      ],
    );
  }
}

class AyudaScreen extends StatelessWidget {
  const AyudaScreen({super.key});

  static const _preguntas = [
    (
      '¿Cómo analizo mi ventilador?',
      'En Inicio toca "Analizar ventilador", acerca el teléfono a 5–15 cm del motor y graba entre 5 y 10 segundos. Al terminar, opcionalmente dinos de qué ventilador se trata y toca "Analizar".'
    ),
    (
      '¿Qué significa el porcentaje?',
      'Cada posible falla muestra qué tan probable es según el sonido. La "confianza" indica qué tan seguro es el resultado en general: si es baja, conviene volver a grabar.'
    ),
    (
      '¿Se guarda mi audio?',
      'No. El audio vive solo en la memoria del teléfono mientras se analiza y se borra al recibir el resultado. Solo se guarda el diagnóstico en tu historial.'
    ),
    (
      '¿Por qué dice "No parece un ventilador"?',
      'El sonido no tuvo el patrón típico de un ventilador: puede haber mucho ruido de fondo o el teléfono estaba muy lejos. Graba otra vez en silencio y más cerca.'
    ),
    (
      '¿El diagnóstico es definitivo?',
      'No. Es una orientación basada en el sonido. Ante olor a quemado, calentamiento o vibración fuerte, apaga el ventilador y consulta a un técnico.'
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return PaginaIOS(
      titulo: 'Ayuda',
      tituloAnterior: 'Perfil',
      hijos: [
        const TituloSeccion('Cómo grabar bien'),
        GrupoLista(
          sangriaSeparador: 58,
          hijos: [
            FilaLista(
              icono: CupertinoIcons.arrow_left_right,
              colorIcono: c.acento,
              titulo: 'Cerca del motor',
              subtitulo: 'Entre 5 y 15 cm, sin tocar las aspas.',
            ),
            FilaLista(
              icono: CupertinoIcons.speaker_slash_fill,
              colorIcono: c.acento,
              titulo: 'En silencio',
              subtitulo: 'Sin música, televisión ni voces.',
            ),
            FilaLista(
              icono: CupertinoIcons.hand_raised_fill,
              colorIcono: c.acento,
              titulo: 'Teléfono quieto',
              subtitulo: 'No tapes el micrófono ni lo muevas.',
            ),
            FilaLista(
              icono: CupertinoIcons.timer,
              colorIcono: c.acento,
              titulo: '5 a 10 segundos',
              subtitulo: 'Mínimo 3; más de 30 no mejora el resultado.',
            ),
          ],
        ),
        const TituloSeccion('Preguntas frecuentes'),
        Tarjeta(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (int i = 0; i < _preguntas.length; i++) ...[
                if (i > 0)
                  Padding(
                    padding: const EdgeInsets.only(left: 16),
                    child: Container(height: 0.5, color: c.separador),
                  ),
                _Pregunta(pregunta: _preguntas[i].$1, respuesta: _preguntas[i].$2),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _Pregunta extends StatefulWidget {
  final String pregunta;
  final String respuesta;
  const _Pregunta({required this.pregunta, required this.respuesta});

  @override
  State<_Pregunta> createState() => _PreguntaState();
}

class _PreguntaState extends State<_Pregunta> {
  bool _abierta = false;

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return InkWell(
      onTap: () => setState(() => _abierta = !_abierta),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(widget.pregunta,
                      style: TextStyle(
                          color: c.texto, fontSize: 16, fontWeight: FontWeight.w500)),
                ),
                AnimatedRotation(
                  turns: _abierta ? 0.5 : 0,
                  duration: const Duration(milliseconds: 180),
                  child: Icon(CupertinoIcons.chevron_down,
                      size: 16, color: c.textoTerciario),
                ),
              ],
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 200),
              alignment: Alignment.topCenter,
              child: _abierta
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(widget.respuesta,
                          style: TextStyle(
                              color: c.textoSecundario, fontSize: 14.5, height: 1.45)),
                    )
                  : const SizedBox(width: double.infinity),
            ),
          ],
        ),
      ),
    );
  }
}

class AcercaDeScreen extends StatelessWidget {
  const AcercaDeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return PaginaIOS(
      titulo: 'Acerca de',
      tituloAnterior: 'Perfil',
      tituloGrande: false,
      hijos: [
        const SizedBox(height: 28),
        const Center(child: LogoApp(tamano: 104)),
        const SizedBox(height: 16),
        Text('YaMeroTruena',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: c.texto,
              fontSize: 26,
              fontWeight: FontWeight.w700,
              letterSpacing: -0.6,
            )),
        const SizedBox(height: 4),
        Text('Versión 1.0.0',
            textAlign: TextAlign.center,
            style: TextStyle(color: c.textoSecundario, fontSize: 14)),
        const SizedBox(height: 28),
        Tarjeta(
          child: Text(
            'YaMeroTruena escucha el sonido de tu ventilador y lo analiza para detectar fallas en rodamientos, aspas o piezas flojas antes de que se descomponga. Te dice qué tan probable es cada falla y qué hacer.',
            style: TextStyle(color: c.texto, fontSize: 15, height: 1.45),
          ),
        ),
        const SizedBox(height: 12),
        GrupoLista(
          hijos: [
            FilaLista(
              icono: CupertinoIcons.waveform_path_ecg,
              colorIcono: const Color(0xFFFF2D55),
              titulo: 'Análisis',
              valor: 'Espectro y envolvente',
            ),
            FilaLista(
              icono: CupertinoIcons.lock_shield_fill,
              colorIcono: const Color(0xFF34C759),
              titulo: 'Audios',
              valor: 'No se guardan',
            ),
            FilaLista(
              icono: CupertinoIcons.device_phone_portrait,
              colorIcono: const Color(0xFF8E8E93),
              titulo: 'Plataforma',
              valor: 'Android y web',
            ),
            FilaLista(
              icono: CupertinoIcons.gift_fill,
              colorIcono: const Color(0xFFFF2D55),
              titulo: 'Precio',
              valor: 'Gratis, sin anuncios',
            ),
          ],
        ),
        GrupoLista(
          titulo: 'Desarrollada por',
          hijos: [
            for (final nombre in const [
              'Luis Rolando Mireles Ramírez',
              'Arturo Enrique Limas de La Fuente',
            ])
              FilaLista(
                icono: CupertinoIcons.person_fill,
                colorIcono: c.acento,
                titulo: nombre,
              ),
          ],
        ),
        const SizedBox(height: 4),
        Tarjeta(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(CupertinoIcons.heart_fill,
                    size: 20, color: const Color(0xFFFF2D55)),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text.rich(
                  TextSpan(children: [
                    const TextSpan(text: 'En honor a '),
                    TextSpan(
                      text: 'Jorge Eduardo García Valera',
                      style: TextStyle(
                          color: c.texto, fontWeight: FontWeight.w600),
                    ),
                    const TextSpan(
                        text:
                            ', quien fue parte del inicio de este proyecto y no pudo acompañarnos hasta el final por motivos personales. Esta app también es suya.'),
                  ]),
                  style: TextStyle(
                      color: c.textoSecundario, fontSize: 14.5, height: 1.45),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        GrupoLista(
          hijos: [
            FilaLista(
              icono: CupertinoIcons.sparkles,
              colorIcono: const Color(0xFF5856D6),
              titulo: 'Ver la bienvenida otra vez',
              onTap: () => Navigator.of(context).push(
                CupertinoPageRoute(
                  fullscreenDialog: true,
                  builder: (ctx) => BienvenidaScreen(
                    textoFinal: 'Listo',
                    alTerminar: () => Navigator.of(ctx).pop(),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}

class TextoLegalScreen extends StatelessWidget {
  final String titulo;
  final List<(String, String)> secciones;

  const TextoLegalScreen.privacidad({super.key})
      : titulo = 'Privacidad',
        secciones = const [
          (
            'Qué guardamos',
            'Tu nombre y correo para tu cuenta, los ventiladores que registres y el resultado de cada análisis (diagnóstico, probabilidades y recomendaciones).'
          ),
          (
            'Qué no guardamos',
            'Las grabaciones de audio. El sonido se mantiene solo en la memoria del teléfono mientras se envía y analiza, y se elimina en cuanto llega el resultado.'
          ),
          (
            'Si entras con Google',
            'Solo recibimos tu nombre, tu correo y un identificador de tu cuenta de Google. No pedimos acceso a tus contactos, archivos ni correos.'
          ),
          (
            'Ubicación',
            'Solo si tocas "Buscar ayuda cerca" te pedimos tu ubicación aproximada (a nivel ciudad) para abrir Google Maps en tu zona. No la guardamos ni la mandamos a nuestro servidor. Si no das permiso, Maps se abre igual.'
          ),
          (
            'Correos',
            'Tu correo solo se usa para mandarte códigos de verificación (al crear tu cuenta o recuperar tu contraseña). No mandamos publicidad.'
          ),
          (
            'Para qué lo usamos',
            'Para mostrarte tu historial, comparar la evolución de cada ventilador y darte recomendaciones. No vendemos ni compartimos tus datos.'
          ),
          (
            'Tus opciones',
            'Puedes borrar análisis individuales o todo tu historial desde Configuración › Datos, y cerrar sesión cuando quieras.'
          ),
        ];

  const TextoLegalScreen.terminos({super.key})
      : titulo = 'Términos de uso',
        secciones = const [
          (
            'Uso orientativo',
            'Los resultados son estimaciones basadas en el sonido y no sustituyen la revisión de un técnico.'
          ),
          (
            'Seguridad',
            'No acerques el teléfono a las aspas en movimiento y desconecta el ventilador antes de cualquier revisión o reparación.'
          ),
          (
            'Responsabilidad',
            'Las reparaciones que realices siguiendo los consejos de la app son bajo tu propio criterio y riesgo.'
          ),
        ];

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return PaginaIOS(
      titulo: titulo,
      tituloAnterior: 'Configuración',
      hijos: [
        for (final s in secciones) ...[
          Text(s.$1,
              style: TextStyle(
                  color: c.texto, fontSize: 17, fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(s.$2,
              style: TextStyle(color: c.textoSecundario, fontSize: 15, height: 1.5)),
          const SizedBox(height: 22),
        ],
      ],
    );
  }
}
