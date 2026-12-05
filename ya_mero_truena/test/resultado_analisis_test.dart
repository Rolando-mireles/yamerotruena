import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ya_mero_truena/graficas_resultado.dart';
import 'package:ya_mero_truena/resultado_analisis.dart';
import 'package:ya_mero_truena/tema/tema.dart';

void main() {
  final datos =
      jsonDecode(
            File('test/datos/resultado_falla_techo.json').readAsStringSync(),
          )
          as Map<String, dynamic>;

  Future<void> abrir(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532 * 6);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        theme: construirTema(Brightness.light),
        home: ResultadoAnalisisScreen(datosAnalisis: datos),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('semáforo en rojo y gráficas visibles', (tester) async {
    await abrir(tester);
    expect(find.byType(Semaforo), findsOneWidget);
    expect(find.textContaining('Rojo'), findsOneWidget);
    expect(find.byType(GraficaNivelDano), findsOneWidget);
    expect(find.byType(GraficaFallas), findsOneWidget);
    expect(find.byType(GraficaEspectro), findsOneWidget);
    expect(find.byType(GraficaTiempo), findsOneWidget);
  });

  testWidgets('recomendaciones: seguridad primero y pasos desplegables', (
    tester,
  ) async {
    await abrir(tester);
    final seguridad = find.textContaining('Deja de usarlo');
    final otra = find.textContaining('No lo uses hasta revisarlo');
    expect(seguridad, findsOneWidget);
    expect(otra, findsOneWidget);
    expect(
      tester.getTopLeft(seguridad).dy,
      lessThan(tester.getTopLeft(otra).dy),
    );

    final paso = find.textContaining('el cable y la clavija');
    expect(paso, findsNothing);
    await tester.tap(find.textContaining('Cómo hacerlo').first);
    await tester.pumpAndSettle();
    expect(paso, findsOneWidget);
    expect(find.text('Ocultar pasos'), findsOneWidget);
  });
}
