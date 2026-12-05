import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../../escuchar_ruido.dart';
import '../../resultado_analisis.dart';
import '../../servicio_historial.dart';
import '../../tema/componentes.dart';
import '../../tema/tema.dart';
import 'evolucion.dart';

enum _Filtro { todos, fallas, sanos }

class HistorialScreen extends StatefulWidget {
  const HistorialScreen({super.key});

  @override
  State<HistorialScreen> createState() => _HistorialScreenState();
}

class _HistorialScreenState extends State<HistorialScreen> {
  List<Map<String, dynamic>> _analisis = [];
  bool _cargando = true;
  _Filtro _filtro = _Filtro.todos;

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
    final lista = await ServicioHistorial.cargarHistorial();
    if (!mounted) return;
    setState(() {
      _analisis = lista;
      _cargando = false;
    });
  }

  List<Map<String, dynamic>> get _filtrados => _analisis.where((r) {
        final e = r['estado']?.toString();
        return switch (_filtro) {
          _Filtro.todos => true,
          _Filtro.fallas => EstadoVisual.esFalla(e),
          _Filtro.sanos => e == 'sano',
        };
      }).toList();

  Map<String, List<Map<String, dynamic>>> _porMes(
      List<Map<String, dynamic>> lista) {
    const meses = [
      'Enero', 'Febrero', 'Marzo', 'Abril', 'Mayo', 'Junio', 'Julio',
      'Agosto', 'Septiembre', 'Octubre', 'Noviembre', 'Diciembre',
    ];
    final grupos = <String, List<Map<String, dynamic>>>{};
    for (final r in lista) {
      final f = DateTime.tryParse(r['fechaIso']?.toString() ?? '');
      final clave = f == null ? 'Sin fecha' : '${meses[f.month - 1]} ${f.year}';
      grupos.putIfAbsent(clave, () => []).add(r);
    }
    return grupos;
  }

  Future<bool> _confirmarEliminar(Map<String, dynamic> r) async {
    final ok = await confirmar(
      context,
      titulo: '¿Eliminar este análisis?',
      mensaje: r['titulo']?.toString(),
      textoConfirmar: 'Eliminar',
      destructivo: true,
    );
    if (!ok) return false;
    try {
      await ServicioHistorial.eliminarAnalisis(r['fechaIso']?.toString() ?? '');
      return true;
    } catch (e) {
      if (mounted) mostrarMensaje(context, 'No se pudo eliminar: $e');
      return false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final lista = _filtrados;
    final grupos = _porMes(lista);

    return PaginaIOS(
      titulo: 'Historial',
      esPestana: true,
      alRefrescar: _cargar,
      hijos: [
        if (_cargando)
          const Padding(
            padding: EdgeInsets.only(top: 80),
            child: CupertinoActivityIndicator(),
          )
        else if (_analisis.isEmpty)
          EstadoVacio(
            icono: CupertinoIcons.clock,
            titulo: 'Sin análisis todavía',
            texto:
                'Cuando analices un ventilador, el resultado se guardará aquí para que puedas compararlo después.',
            accion: SizedBox(
              width: 220,
              child: FilledButton(
                onPressed: () => Navigator.push(
                  context,
                  CupertinoPageRoute(
                    fullscreenDialog: true,
                    builder: (_) => const EscucharRuido(),
                  ),
                ),
                child: const Text('Analizar ahora'),
              ),
            ),
          )
        else ...[
          if (TarjetaEvolucion.hayDatos(_analisis)) ...[
            const TituloSeccion('Evolución'),
            TarjetaEvolucion(historial: _analisis),
            const SizedBox(height: 8),
          ],
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: CupertinoSlidingSegmentedControl<_Filtro>(
              groupValue: _filtro,
              backgroundColor: c.superficieAlta,
              thumbColor: c.esOscuro ? const Color(0xFF636366) : c.superficie,
              onValueChanged: (v) => setState(() => _filtro = v ?? _Filtro.todos),
              children: {
                _Filtro.todos: _segmento(c, 'Todos'),
                _Filtro.fallas: _segmento(c, 'Con falla'),
                _Filtro.sanos: _segmento(c, 'Sanos'),
              },
            ),
          ),
          const SizedBox(height: 20),
          if (lista.isEmpty)
            EstadoVacio(
              icono: _filtro == _Filtro.fallas
                  ? CupertinoIcons.checkmark_seal
                  : CupertinoIcons.tray,
              titulo: _filtro == _Filtro.fallas
                  ? 'Ninguna falla registrada'
                  : 'Nada por aquí',
              texto: 'Prueba con otro filtro.',
            ),
          for (final e in grupos.entries)
            GrupoLista(
              titulo: e.key,
              sangriaSeparador: 66,
              hijos: [
                for (final r in e.value)
                  Dismissible(
                    key: ValueKey(r['fechaIso']),
                    direction: DismissDirection.endToStart,
                    confirmDismiss: (_) => _confirmarEliminar(r),
                    onDismissed: (_) => setState(() => _analisis.remove(r)),
                    background: Container(
                      color: c.peligro,
                      alignment: Alignment.centerRight,
                      padding: const EdgeInsets.only(right: 22),
                      child: const Icon(CupertinoIcons.trash,
                          color: Colors.white, size: 22),
                    ),
                    child: _FilaAnalisis(
                      registro: r,
                      onTap: () => Navigator.push(
                        context,
                        CupertinoPageRoute(
                          builder: (_) =>
                              ResultadoAnalisisScreen.desdeRegistro(r),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              'Desliza un análisis a la izquierda para eliminarlo.',
              textAlign: TextAlign.center,
              style: TextStyle(color: c.textoTerciario, fontSize: 12.5),
            ),
          ),
        ],
      ],
    );
  }

  Widget _segmento(AppColores c, String t) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 7),
        child: Text(t, style: TextStyle(color: c.texto, fontSize: 13.5)),
      );
}

class _FilaAnalisis extends StatelessWidget {
  final Map<String, dynamic> registro;
  final VoidCallback onTap;
  const _FilaAnalisis({required this.registro, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final ev = EstadoVisual.de(context, registro['estado']?.toString());
    final confianza = (registro['confianza'] as num?)?.round() ?? 0;
    final nombre = registro['ventiladorNombre']?.toString() ?? 'Mi ventilador';

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            IconoCirculo(icono: ev.icono, color: ev.color, tamano: 40),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    registro['titulo']?.toString() ?? ev.etiqueta,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: c.texto,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                      letterSpacing: -0.3,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$nombre · ${fechaRelativa(registro['fechaIso']?.toString())}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(color: c.textoSecundario, fontSize: 13.5),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text('$confianza%',
                style: TextStyle(
                  color: ev.color,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                )),
            const SizedBox(width: 6),
            Icon(CupertinoIcons.chevron_forward, size: 17, color: c.textoTerciario),
          ],
        ),
      ),
    );
  }
}
