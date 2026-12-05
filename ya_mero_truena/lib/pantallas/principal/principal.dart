import 'package:flutter/material.dart';

import '../../consejos.dart';
import '../../menu_inferior.dart';
import '../../perfil.dart';
import '../historial/historial.dart';
import 'inicio.dart';

class PantallaPrincipal extends StatefulWidget {
  const PantallaPrincipal({super.key});

  static final ValueNotifier<int> pestana = ValueNotifier<int>(0);

  static void irAPestana(BuildContext context, int indice) {
    Navigator.of(context).popUntil((r) => r.isFirst);
    pestana.value = indice;
  }

  @override
  State<PantallaPrincipal> createState() => _PantallaPrincipalState();
}

class _PantallaPrincipalState extends State<PantallaPrincipal> {
  static const _pestanas = <Widget>[
    PestanaInicio(),
    HistorialScreen(),
    ConsejosScreen(esPestana: true),
    PerfilScreen(),
  ];

  @override
  void initState() {
    super.initState();
    PantallaPrincipal.pestana.value = 0;
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: PantallaPrincipal.pestana,
      builder: (context, indice, _) => PopScope(
        canPop: indice == 0,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) PantallaPrincipal.pestana.value = 0;
        },
        child: Scaffold(
          body: IndexedStack(index: indice, children: _pestanas),
          bottomNavigationBar: MenuInferior(
            indiceSeleccionado: indice,
            alSeleccionar: (i) => PantallaPrincipal.pestana.value = i,
          ),
        ),
      ),
    );
  }
}
