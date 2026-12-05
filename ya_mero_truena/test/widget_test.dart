import 'package:flutter_test/flutter_test.dart';

import 'package:ya_mero_truena/main.dart';
import 'package:ya_mero_truena/preferencias.dart';

void main() {
  testWidgets('La primera vez abre la bienvenida y "Omitir" lleva al login',
      (tester) async {
    Preferencias.bienvenidaVista = false;
    await tester.pumpWidget(const YaMeroTruenaApp());
    await tester.pumpAndSettle();

    expect(find.text('Bienvenido a YaMeroTruena'), findsOneWidget);
    await tester.tap(find.text('Siguiente'));
    await tester.pumpAndSettle();
    expect(find.text('Hecha para todos'), findsOneWidget);

    await tester.tap(find.text('Omitir'));
    await tester.pumpAndSettle();
    expect(Preferencias.bienvenidaVista, isTrue);
    expect(find.text('Iniciar sesión'), findsOneWidget);
  });

  testWidgets('Sin sesión (bienvenida ya vista) abre el inicio de sesión',
      (tester) async {
    Preferencias.bienvenidaVista = true;
    await tester.pumpWidget(const YaMeroTruenaApp());
    await tester.pumpAndSettle();

    expect(find.text('YaMeroTruena'), findsOneWidget);
    expect(find.text('Iniciar sesión'), findsOneWidget);
    expect(find.text('Continuar con Google'), findsOneWidget);
    expect(find.text('¿Olvidaste tu contraseña?'), findsOneWidget);
  });
}
