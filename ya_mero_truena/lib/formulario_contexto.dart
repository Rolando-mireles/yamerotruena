import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import 'modelo_contexto.dart';
import 'tema/tema.dart';

class RespuestaContexto {
  final ContextoVentilador? contexto;
  const RespuestaContexto(this.contexto);
}

Future<RespuestaContexto?> mostrarFormularioContexto(
  BuildContext context, {
  required List<ContextoVentilador> ventiladores,
}) {
  return showModalBottomSheet<RespuestaContexto>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (_) => _FormularioContexto(ventiladores: ventiladores),
  );
}

class _FormularioContexto extends StatefulWidget {
  final List<ContextoVentilador> ventiladores;
  const _FormularioContexto({required this.ventiladores});

  @override
  State<_FormularioContexto> createState() => _FormularioContextoState();
}

class _FormularioContextoState extends State<_FormularioContexto> {
  static const _tipos = ['techo', 'pedestal', 'torre', 'pared', 'mesa', 'otro'];
  static const _velocidades = ['baja', 'media', 'alta'];
  static const _ruidosDesde = ['hoy', 'dias', 'semanas'];
  static const _sintomas = [
    'vibracion',
    'ruido al arrancar',
    'olor',
    'se calienta',
    'pierde velocidad',
    'ninguno',
  ];

  ContextoVentilador? _sel;
  bool _nuevo = false;
  final _nombre = TextEditingController();
  final _edad = TextEditingController();
  String? _tipo;
  String? _velocidad;
  String? _ruidoDesde;
  final Set<String> _sint = {};

  @override
  void initState() {
    super.initState();
    if (widget.ventiladores.isEmpty) {
      _nuevo = true;
      _nombre.text = 'Mi ventilador';
    } else {
      _cargar(widget.ventiladores.first);
    }
  }

  @override
  void dispose() {
    _nombre.dispose();
    _edad.dispose();
    super.dispose();
  }

  void _cargar(ContextoVentilador v) {
    _sel = v;
    _nuevo = false;
    _tipo = v.tipo;
    _velocidad = v.velocidad;
    _ruidoDesde = v.ruidoDesde;
    _edad.text = v.edadAnios?.toString() ?? '';
    _sint
      ..clear()
      ..addAll(v.sintomas);
  }

  void _elegirNuevo() {
    setState(() {
      _sel = null;
      _nuevo = true;
      _nombre.text = 'Ventilador ${widget.ventiladores.length + 1}';
      _tipo = null;
      _velocidad = null;
      _ruidoDesde = null;
      _edad.clear();
      _sint.clear();
    });
  }

  void _analizar() {
    final id = _sel?.ventiladorId ??
        'ventilador-${DateTime.now().millisecondsSinceEpoch}';
    final nombre = _nuevo
        ? (_nombre.text.trim().isEmpty ? 'Mi ventilador' : _nombre.text.trim())
        : (_sel?.nombre ?? 'Mi ventilador');
    Navigator.pop(
      context,
      RespuestaContexto(ContextoVentilador(
        ventiladorId: id,
        nombre: nombre,
        tipo: _tipo,
        edadAnios: int.tryParse(_edad.text.trim()),
        velocidad: _velocidad,
        sintomas: _sint.toList(),
        ruidoDesde: _ruidoDesde,
        horasPorDia: _sel?.horasPorDia,
        ultimoMantenimiento: _sel?.ultimoMantenimiento,
        numAspas: _sel?.numAspas,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
            child: Text(
              '¿De qué ventilador es?',
              style: TextStyle(
                color: c.texto,
                fontSize: 22,
                fontWeight: FontWeight.w700,
                letterSpacing: -0.5,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: Text(
              'Opcional. Con estos datos el diagnóstico se ajusta mejor y podrás comparar resultados.',
              style: TextStyle(color: c.textoSecundario, fontSize: 14, height: 1.35),
            ),
          ),
          Flexible(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _etiqueta(c, 'Ventilador'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final v in widget.ventiladores)
                        _chip(
                          c,
                          v.nombre,
                          !_nuevo && _sel?.ventiladorId == v.ventiladorId,
                          () => setState(() => _cargar(v)),
                          icono: CupertinoIcons.wind,
                        ),
                      _chip(c, 'Nuevo', _nuevo, _elegirNuevo,
                          icono: CupertinoIcons.add),
                    ],
                  ),
                  if (_nuevo) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _nombre,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        hintText: 'Nombre (p. ej. Ventilador del cuarto)',
                      ),
                    ),
                  ],
                  _etiqueta(c, 'Tipo'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final t in _tipos)
                        _chip(c, _cap(t), _tipo == t,
                            () => setState(() => _tipo = _tipo == t ? null : t)),
                    ],
                  ),
                  _etiqueta(c, 'Velocidad al grabar'),
                  _segmentado(
                    c,
                    _velocidades,
                    _velocidad,
                    (v) => setState(() => _velocidad = v),
                    _cap,
                  ),
                  _etiqueta(c, 'Síntomas'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final s in _sintomas)
                        _chip(
                          c,
                          ContextoVentilador.etiquetaSintoma(s),
                          _sint.contains(s),
                          () => setState(() {
                            if (s == 'ninguno') {
                              final activo = _sint.contains(s);
                              _sint.clear();
                              if (!activo) _sint.add(s);
                            } else {
                              _sint.remove('ninguno');
                              _sint.contains(s) ? _sint.remove(s) : _sint.add(s);
                            }
                          }),
                        ),
                    ],
                  ),
                  _etiqueta(c, 'El ruido se escucha desde'),
                  _segmentado(
                    c,
                    _ruidosDesde,
                    _ruidoDesde,
                    (v) => setState(() => _ruidoDesde = v),
                    ContextoVentilador.etiquetaRuidoDesde,
                  ),
                  _etiqueta(c, 'Antigüedad (años)'),
                  SizedBox(
                    width: 140,
                    child: TextField(
                      controller: _edad,
                      keyboardType: TextInputType.number,
                      decoration: const InputDecoration(hintText: 'Ej. 3'),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
              child: Column(
                children: [
                  FilledButton(
                    onPressed: _analizar,
                    child: const Text('Analizar'),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () =>
                        Navigator.pop(context, const RespuestaContexto(null)),
                    child: const Text('Omitir y analizar'),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  Widget _etiqueta(AppColores c, String t) => Padding(
        padding: const EdgeInsets.only(top: 18, bottom: 8),
        child: Text(
          t.toUpperCase(),
          style: TextStyle(color: c.textoSecundario, fontSize: 12.5),
        ),
      );

  Widget _chip(AppColores c, String texto, bool activo, VoidCallback onTap,
      {IconData? icono}) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: activo ? c.acento : c.superficie,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icono != null) ...[
              Icon(icono, size: 15, color: activo ? c.sobreAcento : c.textoSecundario),
              const SizedBox(width: 5),
            ],
            Text(
              texto,
              style: TextStyle(
                color: activo ? c.sobreAcento : c.texto,
                fontSize: 14,
                fontWeight: activo ? FontWeight.w600 : FontWeight.w400,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _segmentado(AppColores c, List<String> opciones, String? actual,
      ValueChanged<String?> cambio, String Function(String) etiqueta) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: c.superficieAlta,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          for (final o in opciones)
            Expanded(
              child: GestureDetector(
                onTap: () => cambio(actual == o ? null : o),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: actual == o ? c.superficie : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: actual == o
                        ? [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: 0.08),
                              blurRadius: 4,
                              offset: const Offset(0, 1),
                            )
                          ]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    etiqueta(o),
                    style: TextStyle(
                      color: c.texto,
                      fontSize: 13.5,
                      fontWeight: actual == o ? FontWeight.w600 : FontWeight.w400,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
