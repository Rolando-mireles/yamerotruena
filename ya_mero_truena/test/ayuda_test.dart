import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ya_mero_truena/ayuda/buscar_ayuda.dart';
import 'package:ya_mero_truena/ayuda/conoce_tu_ventilador.dart';
import 'package:ya_mero_truena/ayuda/reparar_o_comprar.dart';
import 'package:ya_mero_truena/resultado_analisis.dart';
import 'package:ya_mero_truena/tema/tema.dart';

void main() {
  group('¿Lo reparo o compro otro?', () {
    test('sano o sin diagnóstico: no hay tarjeta', () {
      expect(estimarCosto(estado: 'sano', fallaPrincipal: null), isNull);
      expect(estimarCosto(estado: 'no_es_ventilador', fallaPrincipal: null),
          isNull);
    });

    test('falla temprana de rodamiento: conviene repararlo uno mismo', () {
      final e = estimarCosto(
        estado: 'falla_temprana',
        fallaPrincipal: 'Falla de rodamiento',
        contexto: {'tipo': 'pedestal', 'edadAnios': 3},
      )!;
      expect(e.veredicto, Veredicto.reparar);
      expect(e.tuMismo, isNotNull);
      expect(e.tuMismo!.que, contains('lubricar'));
      expect(e.nuevo.precio, (min: 600, max: 1500));
      expect(e.ayuda, TipoAyuda.motores);
    });

    test('ventilador viejo con falla avanzada: considera comprar otro', () {
      final e = estimarCosto(
        estado: 'falla_avanzada',
        fallaPrincipal: 'Falla de rodamiento',
        contexto: {'tipo': 'techo', 'edadAnios': 16},
      )!;
      expect(e.veredicto, Veredicto.comprar);
      expect(e.razon, contains('16 años'));
      expect(e.tuMismo, isNull);
    });

    test('motor que huele a quemado: rebobinar casi cuesta uno nuevo', () {
      final e = estimarCosto(
        estado: 'falla_avanzada',
        fallaPrincipal: 'Desgaste o falta de lubricación',
        contexto: {'tipo': 'mesa', 'sintomas': ['olor']},
      )!;
      expect(e.veredicto, Veredicto.comprar);
      expect(e.tecnico.que, 'Rebobinar el motor');
      expect(e.razon, isNot(contains('null')));
    });

    test('síntomas de capacitor suman la pieza', () {
      final e = estimarCosto(
        estado: 'falla_temprana',
        fallaPrincipal: 'Holgura o pieza suelta',
        contexto: {'sintomas': ['ruido al arrancar']},
      )!;
      expect(e.tuMismo!.que, contains('capacitor'));
      expect(e.ayuda, TipoAyuda.refacciones);
    });

    test('formato de pesos', () {
      expect(pesos(1500), '\$1,500');
      expect(pesos(80), '\$80');
      expect(rangoTexto((min: 600, max: 12000)), '\$600 – \$12,000');
    });
  });

  test('Buscar ayuda: liga de Google Maps', () {
    final url = urlMaps('refaccionaria eléctrica');
    expect(url.host, 'www.google.com');
    expect(url.queryParameters['api'], '1');
    expect(url.queryParameters['query'], 'refaccionaria eléctrica cerca de mí');

    final cerca = urlMaps('embobinado de motores eléctricos',
        cerca: (lat: 20.676712, lng: -103.347498));
    expect(cerca.host, 'www.google.com');
    expect(Uri.decodeFull(cerca.path),
        '/maps/search/embobinado de motores eléctricos/@20.68,-103.35,13z');
    expect(cerca.hasQuery, isFalse);
    expect(ayudaRecomendada(falla: 'Desbalanceo de aspas'), TipoAyuda.taller);
    expect(ayudaRecomendada(sintomas: ['se calienta']), TipoAyuda.motores);
  });

  testWidgets('Conoce tu ventilador: abre en la pieza y cambia al tocar',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2532 * 2);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
      theme: construirTema(Brightness.light),
      home: ConoceTuVentiladorScreen(
          parteInicial: parteDeFalla('Holgura o pieza suelta')),
    ));
    await tester.pumpAndSettle();
    expect(find.text('5. Rejilla y tornillos'), findsNWidgets(2));
    expect(find.text('Holgura o pieza suelta.'), findsOneWidget);

    await tester.tap(find.text('1'));
    await tester.pumpAndSettle();
    expect(find.text('Desbalanceo de aspas.'), findsOneWidget);
  });

  testWidgets('¿Funcionó la reparación? compara con el análisis anterior',
      (tester) async {
    tester.view.physicalSize = const Size(1170, 2532 * 6);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    final datos = jsonDecode(
      File('test/datos/resultado_falla_techo.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final previo = {
      'fechaIso': '2026-11-20T18:00:00.000',
      'estado': 'falla_temprana',
      'recomendacionesHechas': [true, false],
      'datosAnalisis': {
        'diagnostico': {
          'estado': 'falla_temprana',
          'recomendacionesDetalladas': [
            {
              'texto': 'Lubrica el rodamiento.',
              'prioridad': 'alta',
              'categoria': 'ventilador',
            },
            {
              'texto': 'Graba más cerca.',
              'prioridad': 'baja',
              'categoria': 'grabacion',
            },
          ],
          'graficas': {
            'dano': {'valor': 45, 'temprana': 42, 'avanzada': 70, 'porFalla': {}},
          },
        },
      },
    };
    await tester.pumpWidget(MaterialApp(
      theme: construirTema(Brightness.light),
      home: ResultadoAnalisisScreen(datosAnalisis: datos, analisisPrevio: previo),
    ));
    await tester.pumpAndSettle();

    expect(find.text('¿Funcionó la reparación?'), findsOneWidget);
    expect(find.text('Siguió empeorando'), findsOneWidget);
    expect(find.text('Lubrica el rodamiento.'), findsOneWidget);
    expect(find.text('45'), findsOneWidget);
    expect(find.text('¿Lo reparo o compro otro?'), findsOneWidget);
    expect(find.text('Buscar ayuda cerca'), findsNWidgets(2));
  });
}
