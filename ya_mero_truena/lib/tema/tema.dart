import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import '../almacen_local.dart';

@immutable
class AppColores extends ThemeExtension<AppColores> {
  final Color fondo;

  final Color superficie;

  final Color superficieAlta;

  final Color texto;
  final Color textoSecundario;
  final Color textoTerciario;
  final Color separador;

  final Color acento;

  final Color acentoSuave;

  final Color sobreAcento;

  final Color exito;
  final Color advertencia;
  final Color peligro;

  const AppColores({
    required this.fondo,
    required this.superficie,
    required this.superficieAlta,
    required this.texto,
    required this.textoSecundario,
    required this.textoTerciario,
    required this.separador,
    required this.acento,
    required this.acentoSuave,
    required this.sobreAcento,
    required this.exito,
    required this.advertencia,
    required this.peligro,
  });

  static const claro = AppColores(
    fondo: Color(0xFFF2F2F7),
    superficie: Color(0xFFFFFFFF),
    superficieAlta: Color(0xFFEDEEF2),
    texto: Color(0xFF1C1C1E),
    textoSecundario: Color(0xFF6C6C70),
    textoTerciario: Color(0xFFAEAEB2),
    separador: Color(0xFFE3E3E8),
    acento: Color(0xFF003B78),
    acentoSuave: Color(0xFFE3ECF7),
    sobreAcento: Color(0xFFFFFFFF),
    exito: Color(0xFF248A3D),
    advertencia: Color(0xFFC75F00),
    peligro: Color(0xFFD70015),
  );

  static const oscuro = AppColores(
    fondo: Color(0xFF000000),
    superficie: Color(0xFF1C1C1E),
    superficieAlta: Color(0xFF2C2C2E),
    texto: Color(0xFFF5F5F7),
    textoSecundario: Color(0xFF98989F),
    textoTerciario: Color(0xFF5E5E63),
    separador: Color(0xFF38383A),
    acento: Color(0xFF6FA8F0),
    acentoSuave: Color(0xFF14243A),
    sobreAcento: Color(0xFF001A38),
    exito: Color(0xFF30D158),
    advertencia: Color(0xFFFF9F0A),
    peligro: Color(0xFFFF453A),
  );

  static AppColores de(BuildContext context) =>
      Theme.of(context).extension<AppColores>() ?? claro;

  bool get esOscuro => fondo.computeLuminance() < 0.1;

  Color tenue(Color color) =>
      color.withValues(alpha: esOscuro ? 0.18 : 0.11);

  @override
  AppColores copyWith({
    Color? fondo,
    Color? superficie,
    Color? superficieAlta,
    Color? texto,
    Color? textoSecundario,
    Color? textoTerciario,
    Color? separador,
    Color? acento,
    Color? acentoSuave,
    Color? sobreAcento,
    Color? exito,
    Color? advertencia,
    Color? peligro,
  }) {
    return AppColores(
      fondo: fondo ?? this.fondo,
      superficie: superficie ?? this.superficie,
      superficieAlta: superficieAlta ?? this.superficieAlta,
      texto: texto ?? this.texto,
      textoSecundario: textoSecundario ?? this.textoSecundario,
      textoTerciario: textoTerciario ?? this.textoTerciario,
      separador: separador ?? this.separador,
      acento: acento ?? this.acento,
      acentoSuave: acentoSuave ?? this.acentoSuave,
      sobreAcento: sobreAcento ?? this.sobreAcento,
      exito: exito ?? this.exito,
      advertencia: advertencia ?? this.advertencia,
      peligro: peligro ?? this.peligro,
    );
  }

  @override
  AppColores lerp(ThemeExtension<AppColores>? other, double t) {
    if (other is! AppColores) return this;
    return AppColores(
      fondo: Color.lerp(fondo, other.fondo, t)!,
      superficie: Color.lerp(superficie, other.superficie, t)!,
      superficieAlta: Color.lerp(superficieAlta, other.superficieAlta, t)!,
      texto: Color.lerp(texto, other.texto, t)!,
      textoSecundario: Color.lerp(textoSecundario, other.textoSecundario, t)!,
      textoTerciario: Color.lerp(textoTerciario, other.textoTerciario, t)!,
      separador: Color.lerp(separador, other.separador, t)!,
      acento: Color.lerp(acento, other.acento, t)!,
      acentoSuave: Color.lerp(acentoSuave, other.acentoSuave, t)!,
      sobreAcento: Color.lerp(sobreAcento, other.sobreAcento, t)!,
      exito: Color.lerp(exito, other.exito, t)!,
      advertencia: Color.lerp(advertencia, other.advertencia, t)!,
      peligro: Color.lerp(peligro, other.peligro, t)!,
    );
  }
}

ThemeData construirTema(Brightness brillo) {
  final c = brillo == Brightness.dark ? AppColores.oscuro : AppColores.claro;

  final esquema = ColorScheme.fromSeed(
    seedColor: const Color(0xFF003B78),
    brightness: brillo,
  ).copyWith(
    primary: c.acento,
    onPrimary: c.sobreAcento,
    surface: c.superficie,
    onSurface: c.texto,
    error: c.peligro,
    outline: c.separador,
    outlineVariant: c.separador,
  );

  final base = ThemeData(
    useMaterial3: true,
    brightness: brillo,
    colorScheme: esquema,
  );

  final textos = base.textTheme.apply(
    bodyColor: c.texto,
    displayColor: c.texto,
  );

  return base.copyWith(
    scaffoldBackgroundColor: c.fondo,
    canvasColor: c.fondo,
    dividerColor: c.separador,
    splashFactory: NoSplash.splashFactory,
    highlightColor: c.texto.withValues(alpha: 0.05),
    textTheme: textos.copyWith(
      titleLarge: textos.titleLarge?.copyWith(
          fontWeight: FontWeight.w700, letterSpacing: -0.4),
      titleMedium: textos.titleMedium?.copyWith(
          fontWeight: FontWeight.w600, letterSpacing: -0.2),
      bodyLarge: textos.bodyLarge?.copyWith(letterSpacing: -0.2),
      bodyMedium: textos.bodyMedium?.copyWith(letterSpacing: -0.1),
    ),
    extensions: [c],
    pageTransitionsTheme: const PageTransitionsTheme(builders: {
      TargetPlatform.android: CupertinoPageTransitionsBuilder(),
      TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.windows: CupertinoPageTransitionsBuilder(),
      TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
      TargetPlatform.linux: CupertinoPageTransitionsBuilder(),
    }),
    cupertinoOverrideTheme: CupertinoThemeData(
      brightness: brillo,
      primaryColor: c.acento,
      scaffoldBackgroundColor: c.fondo,
      barBackgroundColor: c.fondo.withValues(alpha: 0.86),
      textTheme: CupertinoTextThemeData(
        primaryColor: c.acento,
        textStyle: TextStyle(color: c.texto, fontSize: 17, letterSpacing: -0.4),
        navTitleTextStyle: TextStyle(
          color: c.texto,
          fontSize: 17,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.4,
        ),
        navLargeTitleTextStyle: TextStyle(
          color: c.texto,
          fontSize: 32,
          fontWeight: FontWeight.w700,
          letterSpacing: -0.8,
        ),
        navActionTextStyle: TextStyle(color: c.acento, fontSize: 17),
      ),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: c.fondo,
      foregroundColor: c.texto,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: c.acento,
        foregroundColor: c.sobreAcento,
        disabledBackgroundColor: c.superficieAlta,
        disabledForegroundColor: c.textoTerciario,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
            fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: c.acento,
        textStyle: const TextStyle(
            fontSize: 16, fontWeight: FontWeight.w500, letterSpacing: -0.2),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: c.acento,
        minimumSize: const Size.fromHeight(52),
        side: BorderSide.none,
        backgroundColor: c.acentoSuave,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
            fontSize: 17, fontWeight: FontWeight.w600, letterSpacing: -0.3),
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.superficie,
      hintStyle: TextStyle(color: c.textoTerciario),
      labelStyle: TextStyle(color: c.textoSecundario),
      prefixIconColor: c.textoSecundario,
      suffixIconColor: c.textoSecundario,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.acento, width: 1.5),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.peligro, width: 1),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: c.peligro, width: 1.5),
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.esOscuro ? c.superficieAlta : const Color(0xFF2C2C2E),
      contentTextStyle: const TextStyle(color: Colors.white, fontSize: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      elevation: 0,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.fondo,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: c.textoTerciario,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.superficie,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(
      color: c.acento,
      linearTrackColor: c.superficieAlta,
    ),
    checkboxTheme: CheckboxThemeData(
      shape: const CircleBorder(),
      side: BorderSide(color: c.textoTerciario, width: 1.5),
      fillColor: WidgetStateProperty.resolveWith(
        (s) => s.contains(WidgetState.selected) ? c.exito : Colors.transparent,
      ),
    ),
  );
}

class ControladorTema {
  static final ValueNotifier<ThemeMode> modo =
      ValueNotifier<ThemeMode>(ThemeMode.system);

  static const _clave = 'preferencias_tema';

  static Future<void> inicializar() async {
    final datos = await AlmacenLocal.leer(_clave);
    modo.value = _desdeTexto(datos?['modo']?.toString());
  }

  static Future<void> cambiar(ThemeMode nuevo) async {
    modo.value = nuevo;
    await AlmacenLocal.escribir(_clave, {'modo': nuevo.name});
  }

  static ThemeMode _desdeTexto(String? t) {
    switch (t) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  static String etiqueta(ThemeMode m) {
    switch (m) {
      case ThemeMode.light:
        return 'Claro';
      case ThemeMode.dark:
        return 'Oscuro';
      case ThemeMode.system:
        return 'Automático';
    }
  }
}
