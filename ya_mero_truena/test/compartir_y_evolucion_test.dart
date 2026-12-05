import 'dart:convert';
import 'dart:io';

import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ya_mero_truena/graficas_resultado.dart';
import 'package:ya_mero_truena/pantallas/historial/evolucion.dart';
import 'package:ya_mero_truena/resultado_analisis.dart';
import 'package:ya_mero_truena/tema/tema.dart';

void main() {
  final datos = jsonDecode(
    File('test/datos/resultado_falla_techo.json').readAsStringSync(),
  ) as Map<String, dynamic>;

  void pantallaGrande(WidgetTester tester) {
    tester.view.physicalSize = const Size(1170, 2532 * 6);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  testWidgets('Compartir: vista previa y texto para WhatsApp', (tester) async {
    pantallaGrande(tester);
    String? copiado;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (llamada) async {
        if (llamada.method == 'Clipboard.setData') {
          copiado = (llamada.arguments as Map)['text'] as String;
        }
        return null;
      },
    );

    await tester.pumpWidget(MaterialApp(
      theme: construirTema(Brightness.light),
      home: ResultadoAnalisisScreen(
        datosAnalisis: datos,
        contexto: const {'nombre': 'Ventilador de la sala'},
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Compartir resultado'));
    await tester.pumpAndSettle();
    expect(find.text('Enviar por WhatsApp'), findsOneWidget);
    expect(find.byType(Semaforo), findsNWidgets(2));

    await tester.tap(find.text('Copiar texto'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Resumen copiado'), findsOneWidget);

    final dano = danoDeAnalisis(datos)!.valor.round();
    expect(copiado, isNotNull);
    expect(copiado, contains('*YaMeroTruena · Diagnóstico de ventilador*'));
    expect(copiado, contains('Ventilador: Ventilador de la sala'));
    expect(copiado, contains('🔴 *Falla avanzada*'));
    expect(copiado, contains('Nivel de daño: $dano/100'));
    expect(copiado, contains('Qué hacer:'));
    expect(copiado, contains('https://yamerotruena.westus2.cloudapp.azure.com/app'));
  });

  Map<String, dynamic> reg(String id, String nombre, int dias, double valor,
          String estado) =>
      {
        'fechaIso': DateTime.now()
            .subtract(Duration(days: dias))
            .toIso8601String(),
        'ventiladorId': id,
        'ventiladorNombre': nombre,
        'estado': estado,
        'titulo': 'Prueba',
        'datosAnalisis': {
          'diagnostico': {
            'estado': estado,
            'graficas': {
              'dano': {
                'valor': valor,
                'temprana': 42,
                'avanzada': 70,
                'porFalla': {'rodamiento': valor},
              },
            },
          },
        },
      };

  Future<void> mostrar(
      WidgetTester tester, List<Map<String, dynamic>> historial) async {
    await tester.pumpWidget(MaterialApp(
      theme: construirTema(Brightness.light),
      home: Scaffold(
        body: SingleChildScrollView(
          child: TarjetaEvolucion(historial: historial),
        ),
      ),
    ));
    await tester.pumpAndSettle();
  }

  testWidgets('Evolución: va empeorando y se cambia de ventilador',
      (tester) async {
    await mostrar(tester, [
      reg('a', 'Sala', 1, 74, 'falla_avanzada'),
      reg('b', 'Cuarto', 2, 22, 'sano'),
      reg('a', 'Sala', 6, 58, 'falla_temprana'),
      reg('b', 'Cuarto', 9, 52, 'falla_temprana'),
      reg('a', 'Sala', 15, 31, 'sano'),
      {...reg('a', 'Sala', 20, 99, 'no_es_ventilador')},
    ]);

    expect(find.text('Va empeorando'), findsOneWidget);
    expect(find.textContaining('(58 → 74)'), findsOneWidget);
    expect(find.textContaining('En 3 análisis pasó de 31 a 74'), findsOneWidget);
    final linea = tester.widget<LineChart>(find.byType(LineChart));
    expect(linea.data.lineBarsData.first.spots.map((s) => s.y),
        [31, 58, 74]);

    await tester.tap(find.text('Cuarto'));
    await tester.pumpAndSettle();
    expect(find.text('Va mejorando'), findsOneWidget);
  });

  testWidgets('Evolución: con un solo análisis explica qué hacer',
      (tester) async {
    await mostrar(tester, [reg('a', 'Sala', 1, 40, 'sano')]);
    expect(find.byType(LineChart), findsNothing);
    expect(find.textContaining('Tiene un solo análisis'), findsOneWidget);
  });

  test('Evolución: sin análisis válidos no se muestra', () {
    expect(TarjetaEvolucion.hayDatos([]), isFalse);
    expect(
        TarjetaEvolucion.hayDatos(
            [reg('a', 'Sala', 1, 99, 'audio_invalido')]),
        isFalse);
  });
}
