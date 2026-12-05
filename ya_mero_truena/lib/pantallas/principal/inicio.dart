import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../escuchar_ruido.dart';
import '../../modelo_contexto.dart';
import '../../pantallas_perfil.dart';
import '../../resultado_analisis.dart';
import '../../servicio_historial.dart';
import '../../servicio_sesion.dart';
import '../../tema/componentes.dart';
import '../../tema/tema.dart';
import 'principal.dart';

class PestanaInicio extends StatefulWidget {
  const PestanaInicio({super.key});

  @override
  State<PestanaInicio> createState() => _PestanaInicioState();
}

class _PestanaInicioState extends State<PestanaInicio> {
  List<Map<String, dynamic>> _historial = [];
  List<ContextoVentilador> _ventiladores = [];

  static const _consejosDelDia = [
    'Un zumbido que sube con la velocidad suele venir de los rodamientos.',
    'El polvo en las aspas pesa y las desbalancea: límpialas cada mes.',
    'Si el ventilador tarda en arrancar o pierde fuerza, revisa el capacitor.',
    'Un “clac” rítmico suele ser un tornillo flojo en las aspas o la base.',
    'Analiza tu ventilador cada mes: así notas los cambios antes de una falla.',
    'Graba en silencio, a 10 cm del motor y sin mover el teléfono.',
    'Si huele a quemado, apágalo y desconéctalo antes de revisarlo.',
  ];

  @override
  void initState() {
    super.initState();
    _cargar();
    ServicioHistorial.cambios.addListener(_cargar);
  }

  @override
  void dispose() {
    ServicioHistorial.cambios.removeListener(_cargar);
    super.dispose();
  }

  Future<void> _cargar() async {
    final h = await ServicioHistorial.cargarHistorial();
    final v = await ServicioHistorial.listarVentiladores();
    if (!mounted) return;
    setState(() {
      _historial = h;
      _ventiladores = v;
    });
  }

  Map<String, dynamic>? _ultimoDe(String id) {
    for (final r in _historial) {
      if (r['ventiladorId']?.toString() == id) return r;
    }
    return null;
  }

  void _abrirGrabacion() {
    Navigator.push(
      context,
      CupertinoPageRoute(
        fullscreenDialog: true,
        builder: (_) => const EscucharRuido(),
      ),
    );
  }

  void _abrirRegistro(Map<String, dynamic> registro) {
    Navigator.push(
      context,
      CupertinoPageRoute(
        builder: (_) => ResultadoAnalisisScreen.desdeRegistro(
          registro,
          tituloAnterior: 'Inicio',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final ultimo = _historial.isEmpty ? null : _historial.first;
    final dia = DateTime.now().difference(DateTime(2026)).inDays;
    final consejo = _consejosDelDia[dia % _consejosDelDia.length];

    return ValueListenableBuilder<Usuario?>(
      valueListenable: ServicioSesion.usuario,
      builder: (context, usuario, _) => PaginaIOS(
        titulo: 'Hola, ${usuario?.primerNombre ?? 'de nuevo'}',
        esPestana: true,
        alRefrescar: _cargar,
        accion: CupertinoButton(
          padding: EdgeInsets.zero,
          minimumSize: const Size(34, 34),
          onPressed: () => Navigator.push(
            context,
            CupertinoPageRoute(
              builder: (_) =>
                  const ConfiguracionScreen(tituloAnterior: 'Inicio'),
            ),
          ),
          child: Icon(CupertinoIcons.gear_alt, color: c.acento, size: 25),
        ),
        hijos: [
          _TarjetaAnalizar(onTap: _abrirGrabacion),
          const SizedBox(height: 12),

          TituloSeccion(
            'Último análisis',
            accion: _historial.isEmpty
                ? null
                : CupertinoButton(
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(0, 30),
                    onPressed: () => PantallaPrincipal.pestana.value = 1,
                    child: Text('Ver todo',
                        style: TextStyle(color: c.acento, fontSize: 15)),
                  ),
          ),
          if (ultimo == null)
            Tarjeta(
              child: Row(
                children: [
                  IconoCirculo(
                      icono: CupertinoIcons.waveform, color: c.textoSecundario),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      'Todavía no analizas ningún ventilador. Tu primer resultado aparecerá aquí.',
                      style: TextStyle(
                          color: c.textoSecundario, fontSize: 14, height: 1.4),
                    ),
                  ),
                ],
              ),
            )
          else
            _TarjetaUltimo(registro: ultimo, onTap: () => _abrirRegistro(ultimo)),

          if (_ventiladores.isNotEmpty) ...[
            const TituloSeccion('Mis ventiladores'),
            GrupoLista(
              sangriaSeparador: 60,
              hijos: [
                for (final v in _ventiladores)
                  Builder(builder: (context) {
                    final reg = _ultimoDe(v.ventiladorId);
                    final ev = EstadoVisual.de(context, reg?['estado']?.toString());
                    final detalle = [
                      if (v.tipo != null) _capitalizar(v.tipo!),
                      if (reg != null) fechaRelativa(reg['fechaIso']?.toString()),
                    ].join(' · ');
                    return FilaLista(
                      icono: CupertinoIcons.wind,
                      colorIcono: reg == null ? c.textoSecundario : ev.color,
                      titulo: v.nombre,
                      subtitulo: detalle.isEmpty ? null : detalle,
                      trailing: reg == null ? null : Pildora(ev.etiqueta, color: ev.color),
                      mostrarFlecha: reg != null,
                      onTap: reg == null ? null : () => _abrirRegistro(reg),
                    );
                  }),
              ],
            ),
          ],

          const TituloSeccion('Consejo del día'),
          Tarjeta(
            onTap: () => PantallaPrincipal.pestana.value = 2,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                IconoCirculo(
                    icono: CupertinoIcons.lightbulb_fill,
                    color: const Color(0xFFE0A100)),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(consejo,
                          style: TextStyle(
                              color: c.texto, fontSize: 15, height: 1.4)),
                      const SizedBox(height: 6),
                      Text('Más consejos',
                          style: TextStyle(
                              color: c.acento,
                              fontSize: 14,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _capitalizar(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);
}

class _TarjetaAnalizar extends StatelessWidget {
  final VoidCallback onTap;
  const _TarjetaAnalizar({required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final fondo = c.esOscuro ? const Color(0xFF0F3A6B) : c.acento;
    return Material(
      color: fondo,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withValues(alpha: 0.16),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(CupertinoIcons.mic_fill,
                        color: Colors.white, size: 24),
                  ),
                  const Spacer(),
                  const LogoVentilador(tamano: 44, color: Color(0x33FFFFFF)),
                ],
              ),
              const SizedBox(height: 18),
              const Text(
                'Analizar ventilador',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  letterSpacing: -0.5,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Graba unos segundos de su sonido y te decimos si algo anda mal.',
                style: TextStyle(
                  color: Colors.white.withValues(alpha: 0.8),
                  fontSize: 14.5,
                  height: 1.35,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('Empezar',
                        style: TextStyle(
                            color: fondo,
                            fontWeight: FontWeight.w600,
                            fontSize: 14.5)),
                    const SizedBox(width: 4),
                    Icon(CupertinoIcons.arrow_right, color: fondo, size: 15),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TarjetaUltimo extends StatelessWidget {
  final Map<String, dynamic> registro;
  final VoidCallback onTap;
  const _TarjetaUltimo({required this.registro, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final estado = registro['estado']?.toString();
    final ev = EstadoVisual.de(context, estado);
    final confianza = (registro['confianza'] as num?)?.toInt() ?? 0;
    final nombre = registro['ventiladorNombre']?.toString() ?? 'Mi ventilador';

    return Tarjeta(
      onTap: onTap,
      child: Row(
        children: [
          IconoCirculo(icono: ev.icono, color: ev.color, tamano: 48),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  registro['titulo']?.toString() ?? ev.etiqueta,
                  style: TextStyle(
                    color: c.texto,
                    fontSize: 16.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.3,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '$nombre · ${fechaRelativa(registro['fechaIso']?.toString())}',
                  style: TextStyle(color: c.textoSecundario, fontSize: 13.5),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Pildora(ev.etiqueta, color: ev.color),
                    const SizedBox(width: 8),
                    Text('Confianza $confianza%',
                        style:
                            TextStyle(color: c.textoSecundario, fontSize: 12.5)),
                  ],
                ),
              ],
            ),
          ),
          Icon(CupertinoIcons.chevron_forward, size: 17, color: c.textoTerciario),
        ],
      ),
    );
  }
}
