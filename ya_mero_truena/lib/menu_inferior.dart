import 'dart:ui';

import 'package:flutter/cupertino.dart';

import 'tema/tema.dart';

class MenuInferior extends StatelessWidget {
  final int indiceSeleccionado;
  final ValueChanged<int> alSeleccionar;

  const MenuInferior({
    super.key,
    required this.indiceSeleccionado,
    required this.alSeleccionar,
  });

  static const _opciones = [
    (CupertinoIcons.house, CupertinoIcons.house_fill, 'Inicio'),
    (CupertinoIcons.clock, CupertinoIcons.clock_fill, 'Historial'),
    (CupertinoIcons.lightbulb, CupertinoIcons.lightbulb_fill, 'Consejos'),
    (CupertinoIcons.person_crop_circle, CupertinoIcons.person_crop_circle_fill,
        'Perfil'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return ClipRect(
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: Container(
          decoration: BoxDecoration(
            color: c.superficie.withValues(alpha: c.esOscuro ? 0.82 : 0.9),
            border: Border(
              top: BorderSide(color: c.separador, width: 0.5),
            ),
          ),
          child: SafeArea(
            top: false,
            child: SizedBox(
              height: 54,
              child: Row(
                children: [
                  for (int i = 0; i < _opciones.length; i++)
                    Expanded(child: _opcion(c, i)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _opcion(AppColores c, int i) {
    final (icono, iconoActivo, texto) = _opciones[i];
    final activo = i == indiceSeleccionado;
    final color = activo ? c.acento : c.textoSecundario;
    return Semantics(
      selected: activo,
      button: true,
      label: texto,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => alSeleccionar(i),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(activo ? iconoActivo : icono, color: color, size: 25),
            const SizedBox(height: 3),
            Text(
              texto,
              style: TextStyle(
                color: color,
                fontSize: 10.5,
                fontWeight: activo ? FontWeight.w600 : FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
