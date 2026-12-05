import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

import '../tema/componentes.dart';
import '../tema/tema.dart';

class ParteVentilador {
  final String id;
  final String nombre;
  final IconData icono;
  final String queEs;
  final String comoSuena;
  final String enLaApp;
  final String cuidado;

  final Offset pieza;
  final Offset numero;

  const ParteVentilador({
    required this.id,
    required this.nombre,
    required this.icono,
    required this.queEs,
    required this.comoSuena,
    required this.enLaApp,
    required this.cuidado,
    required this.pieza,
    required this.numero,
  });
}

const partesVentilador = [
  ParteVentilador(
    id: 'aspas',
    nombre: 'Aspas',
    icono: CupertinoIcons.wind,
    queEs: 'Empujan el aire. Son de plástico y van sujetas al eje del motor con una tapa o un tornillo.',
    comoSuena: 'Si tienen polvo, están dobladas o flojas, el ventilador se bambolea y hace un “wom-wom” grave en cada vuelta.',
    enLaApp: 'Desbalanceo de aspas.',
    cuidado: 'Límpialas cada mes con un trapo húmedo (desconectado) y revisa que la tapa esté apretada.',
    pieza: Offset(236, 84),
    numero: Offset(280, 52),
  ),
  ParteVentilador(
    id: 'motor',
    nombre: 'Motor',
    icono: CupertinoIcons.bolt_fill,
    queEs: 'Es el corazón del ventilador: convierte la electricidad en giro. Por dentro tiene bobinas de alambre de cobre.',
    comoSuena: 'Un zumbido eléctrico, que se caliente mucho o que huela a quemado. Si pasa, apágalo y desconéctalo.',
    enLaApp: 'Desgaste, y los síntomas “se calienta” u “olor” del formulario.',
    cuidado: 'Limpia sus rejillas de ventilación para que no se caliente y no lo uses horas seguidas en máxima velocidad.',
    pieza: Offset(115, 118),
    numero: Offset(115, 68),
  ),
  ParteVentilador(
    id: 'rodamientos',
    nombre: 'Rodamientos',
    icono: CupertinoIcons.gear_alt_fill,
    queEs: 'Son las piezas donde gira el eje del motor, una adelante y otra atrás. Pueden ser bujes (anillos de bronce con aceite) o baleros (anillos con bolitas de acero).',
    comoSuena: 'Un zumbido o chirrido que sube con la velocidad, o un golpeteo rítmico. Es la falla más común en ventiladores.',
    enLaApp: 'Falla de rodamiento y desgaste o falta de lubricación.',
    cuidado: 'Unas gotas de aceite ligero (para máquinas de coser) cada 6 meses. No uses WD-40: quita la grasa.',
    pieza: Offset(150, 135),
    numero: Offset(170, 196),
  ),
  ParteVentilador(
    id: 'capacitor',
    nombre: 'Capacitor',
    icono: CupertinoIcons.battery_25,
    queEs: 'Pieza pequeña, casi siempre un cilindro o cubo negro, que le da al motor el “empujón” para arrancar.',
    comoSuena: 'No hace un ruido raro: el ventilador tarda en arrancar, necesita que empujes las aspas o pierde fuerza.',
    enLaApp: 'Lo detectamos por los síntomas que marcas (no por el sonido): “ruido al arrancar” o “pierde velocidad”.',
    cuidado: 'Es barato. Si se agota, se cambia por otro con los mismos µF (vienen impresos en la pieza).',
    pieza: Offset(44, 156),
    numero: Offset(22, 206),
  ),
  ParteVentilador(
    id: 'rejilla',
    nombre: 'Rejilla y tornillos',
    icono: CupertinoIcons.wrench_fill,
    queEs: 'La rejilla protege las aspas; los tornillos y broches mantienen todo unido. Con la vibración se van aflojando.',
    comoSuena: 'Traqueteo o un “clac” metálico irregular, sobre todo al arrancar o al cambiar de velocidad.',
    enLaApp: 'Holgura o pieza suelta.',
    cuidado: 'Cada 6 meses revisa y aprieta los tornillos; usa arandelas de presión donde se aflojen seguido.',
    pieza: Offset(246, 232),
    numero: Offset(280, 262),
  ),
  ParteVentilador(
    id: 'base',
    nombre: 'Base y tubo',
    icono: CupertinoIcons.square_stack_3d_down_right_fill,
    queEs: 'Sostienen el ventilador. En la base suelen ir los botones de velocidad.',
    comoSuena: 'Si está chueca o floja, todo vibra más y el motor se desgasta antes.',
    enLaApp: 'Suma vibración al desbalanceo.',
    cuidado: 'Ponlo en un piso firme y nivelado, y aprieta la perilla del tubo.',
    pieza: Offset(70, 305),
    numero: Offset(26, 272),
  ),
];

String? parteDeFalla(String? falla) {
  final f = (falla ?? '').toLowerCase();
  if (f.contains('rodamiento') || f.contains('desgaste') || f.contains('lubrica')) {
    return 'rodamientos';
  }
  if (f.contains('desbalance') || f.contains('aspa')) return 'aspas';
  if (f.contains('holgura') || f.contains('suelta') || f.contains('floj')) {
    return 'rejilla';
  }
  if (f.contains('motor')) return 'motor';
  if (f.contains('capacitor')) return 'capacitor';
  return null;
}

class ConoceTuVentiladorScreen extends StatefulWidget {
  final String? parteInicial;
  final String tituloAnterior;
  const ConoceTuVentiladorScreen({
    super.key,
    this.parteInicial,
    this.tituloAnterior = 'Consejos',
  });

  @override
  State<ConoceTuVentiladorScreen> createState() =>
      _ConoceTuVentiladorScreenState();
}

class _ConoceTuVentiladorScreenState extends State<ConoceTuVentiladorScreen> {
  late String _elegida = partesVentilador
      .firstWhere((p) => p.id == widget.parteInicial,
          orElse: () => partesVentilador.first)
      .id;
  final _llavesChip = {for (final p in partesVentilador) p.id: GlobalKey()};

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _mostrarChip());
  }

  void _elegir(String id) {
    setState(() => _elegida = id);
    WidgetsBinding.instance.addPostFrameCallback((_) => _mostrarChip());
  }

  void _mostrarChip() {
    final ctx = _llavesChip[_elegida]?.currentContext;
    if (ctx == null || !mounted) return;
    Scrollable.ensureVisible(ctx,
        alignment: 0.5, duration: const Duration(milliseconds: 250));
  }

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    final parte = partesVentilador.firstWhere((p) => p.id == _elegida);
    final indice = partesVentilador.indexOf(parte);

    return PaginaIOS(
      titulo: 'Conoce tu ventilador',
      tituloAnterior: widget.tituloAnterior,
      hijos: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 0, 4, 12),
          child: Text(
            'Toca un número para saber qué hace cada pieza y cómo suena cuando falla.',
            style: TextStyle(color: c.textoSecundario, fontSize: 14.5),
          ),
        ),
        Tarjeta(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Center(
            child: FittedBox(
              child: SizedBox(
                width: 300,
                height: 330,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: CustomPaint(
                        painter: _PintorVentilador(
                          colores: c,
                          elegida: _elegida,
                        ),
                      ),
                    ),
                    for (int i = 0; i < partesVentilador.length; i++)
                      Positioned(
                        left: partesVentilador[i].numero.dx - 17,
                        top: partesVentilador[i].numero.dy - 17,
                        child: _Numero(
                          numero: i + 1,
                          elegido: partesVentilador[i].id == _elegida,
                          etiqueta: partesVentilador[i].nombre,
                          onTap: () => _elegir(partesVentilador[i].id),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 2, bottom: 6),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (int i = 0; i < partesVentilador.length; i++)
                  Padding(
                    key: _llavesChip[partesVentilador[i].id],
                    padding: const EdgeInsets.only(right: 8),
                    child: GestureDetector(
                      onTap: () => _elegir(partesVentilador[i].id),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: partesVentilador[i].id == _elegida
                              ? c.acento
                              : c.superficie,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Text(
                          '${i + 1}. ${partesVentilador[i].nombre}',
                          style: TextStyle(
                            color: partesVentilador[i].id == _elegida
                                ? Colors.white
                                : c.texto,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: Tarjeta(
            key: ValueKey(parte.id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    IconoCuadro(icono: parte.icono, color: c.acento, tamano: 34),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text('${indice + 1}. ${parte.nombre}',
                          style: TextStyle(
                              color: c.texto,
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                              letterSpacing: -0.3)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(parte.queEs,
                    style:
                        TextStyle(color: c.texto, fontSize: 15, height: 1.45)),
                _Apartado(
                    icono: CupertinoIcons.ear,
                    titulo: 'Cómo suena cuando falla',
                    texto: parte.comoSuena),
                _Apartado(
                    icono: CupertinoIcons.waveform_path_ecg,
                    titulo: 'En tu resultado aparece como',
                    texto: parte.enLaApp),
                _Apartado(
                    icono: CupertinoIcons.heart_fill,
                    titulo: 'Cómo cuidarla',
                    texto: parte.cuidado),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
          child: Text(
            'El dibujo es de un ventilador de pedestal. Los de techo, torre y mesa tienen las mismas piezas, acomodadas distinto.',
            style: TextStyle(
                color: c.textoTerciario, fontSize: 12.5, height: 1.35),
          ),
        ),
      ],
    );
  }
}

class _Apartado extends StatelessWidget {
  final IconData icono;
  final String titulo;
  final String texto;
  const _Apartado(
      {required this.icono, required this.titulo, required this.texto});

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icono, size: 17, color: c.acento),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(titulo,
                    style: TextStyle(
                        color: c.texto,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(texto,
                    style: TextStyle(
                        color: c.textoSecundario, fontSize: 14, height: 1.4)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Numero extends StatelessWidget {
  final int numero;
  final bool elegido;
  final String etiqueta;
  final VoidCallback onTap;
  const _Numero({
    required this.numero,
    required this.elegido,
    required this.etiqueta,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final c = AppColores.de(context);
    return Semantics(
      button: true,
      label: etiqueta,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Center(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: elegido ? 30 : 26,
              height: elegido ? 30 : 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: elegido ? c.acento : c.superficie,
                shape: BoxShape.circle,
                border: Border.all(color: c.acento, width: 2),
                boxShadow: elegido
                    ? [
                        BoxShadow(
                            color: c.acento.withValues(alpha: 0.4),
                            blurRadius: 8)
                      ]
                    : null,
              ),
              child: Text('$numero',
                  style: TextStyle(
                    color: elegido ? Colors.white : c.acento,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  )),
            ),
          ),
        ),
      ),
    );
  }
}

class _PintorVentilador extends CustomPainter {
  final AppColores colores;
  final String elegida;
  _PintorVentilador({required this.colores, required this.elegida});

  @override
  void paint(Canvas canvas, Size size) {
    final c = colores;
    final linea = c.textoSecundario;
    final relleno = c.superficieAlta;
    final acento = c.acento;

    Paint fill(String id, [Color? base]) => Paint()
      ..color = id == elegida
          ? acento.withValues(alpha: 0.30)
          : (base ?? relleno);
    Paint borde(String id, [double ancho = 2]) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = id == elegida ? ancho + 0.8 : ancho
      ..color = id == elegida ? acento : linea;

    for (final p in partesVentilador) {
      final sel = p.id == elegida;
      canvas.drawLine(
        p.pieza,
        p.numero,
        Paint()
          ..strokeWidth = sel ? 1.6 : 1
          ..color = sel ? acento : c.textoTerciario.withValues(alpha: 0.7),
      );
    }

    final base = Rect.fromCenter(
        center: const Offset(110, 305), width: 170, height: 30);
    canvas.drawOval(base, fill('base'));
    canvas.drawOval(base, borde('base'));
    final botones = RRect.fromRectAndRadius(
        const Rect.fromLTWH(92, 290, 36, 9), const Radius.circular(3));
    canvas.drawRRect(botones, fill('base', c.superficie));
    canvas.drawRRect(botones, borde('base', 1.2));
    final tubo = RRect.fromRectAndRadius(
        const Rect.fromLTWH(103, 176, 14, 118), const Radius.circular(4));
    canvas.drawRRect(tubo, fill('base'));
    canvas.drawRRect(tubo, borde('base'));
    canvas.drawCircle(const Offset(110, 172), 9, fill('base', c.superficie));
    canvas.drawCircle(const Offset(110, 172), 9, borde('base', 1.6));

    final rejillaAtras =
        Rect.fromCenter(center: const Offset(192, 135), width: 16, height: 176);
    final rejillaFrente =
        Rect.fromCenter(center: const Offset(250, 135), width: 26, height: 200);
    final pr = borde('rejilla', 1.6);
    canvas.drawOval(rejillaAtras, pr);
    canvas.drawOval(rejillaFrente, pr);
    for (final (a, b) in const [
      (Offset(192, 47), Offset(250, 35)),
      (Offset(192, 223), Offset(250, 235)),
      (Offset(196, 90), Offset(259, 80)),
      (Offset(196, 180), Offset(259, 190)),
    ]) {
      canvas.drawLine(a, b, pr);
    }
    canvas.drawCircle(const Offset(246, 232), 5, fill('rejilla', c.superficie));
    canvas.drawCircle(const Offset(246, 232), 5, borde('rejilla', 1.6));

    final collar = RRect.fromRectAndRadius(
        const Rect.fromLTWH(158, 121, 34, 28), const Radius.circular(5));
    canvas.drawRRect(collar, Paint()..color = relleno);
    canvas.drawRRect(collar, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6
      ..color = linea);

    final carcasa = RRect.fromRectAndCorners(
      const Rect.fromLTWH(56, 98, 106, 74),
      topLeft: const Radius.circular(34),
      bottomLeft: const Radius.circular(34),
      topRight: const Radius.circular(10),
      bottomRight: const Radius.circular(10),
    );
    canvas.drawRRect(carcasa, fill('motor'));
    canvas.drawRRect(carcasa, borde('motor'));
    final bobina = RRect.fromRectAndRadius(
        const Rect.fromLTWH(96, 110, 40, 50), const Radius.circular(6));
    final cobre = elegida == 'motor'
        ? acento.withValues(alpha: 0.55)
        : const Color(0xFFC57B3A).withValues(alpha: 0.55);
    canvas.drawRRect(bobina, Paint()..color = cobre);
    for (double y = 114; y < 158; y += 6) {
      canvas.drawLine(Offset(98, y), Offset(134, y),
          Paint()
            ..strokeWidth = 1.2
            ..color = elegida == 'motor'
                ? acento
                : const Color(0xFF9A5A22).withValues(alpha: 0.8));
    }
    for (double y = 112; y <= 158; y += 9) {
      canvas.drawLine(Offset(66, y), Offset(76, y),
          Paint()
            ..strokeWidth = 2
            ..strokeCap = StrokeCap.round
            ..color = linea.withValues(alpha: 0.5));
    }

    canvas.drawLine(
        const Offset(72, 135),
        const Offset(234, 135),
        Paint()
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round
          ..color = linea);

    for (final x in const [84.0, 150.0]) {
      final centro = Offset(x, 135);
      canvas.drawCircle(centro, 8, fill('rodamientos', c.superficie));
      canvas.drawCircle(centro, 8, borde('rodamientos', 1.8));
      canvas.drawCircle(centro, 3.5, borde('rodamientos', 1.4));
    }

    final capacitor = RRect.fromRectAndRadius(
        const Rect.fromLTWH(34, 140, 20, 32), const Radius.circular(4));
    canvas.drawRRect(
        capacitor,
        Paint()
          ..color = elegida == 'capacitor'
              ? acento.withValues(alpha: 0.45)
              : const Color(0xFF3A3A3C));
    canvas.drawRRect(capacitor, borde('capacitor', 1.6));
    canvas.drawLine(const Offset(44, 140), const Offset(60, 128),
        Paint()
          ..strokeWidth = 1.4
          ..color = linea);

    canvas.save();
    canvas.translate(234, 88);
    canvas.rotate(0.12);
    final aspa1 = Rect.fromCenter(center: Offset.zero, width: 13, height: 72);
    canvas.drawOval(aspa1, fill('aspas'));
    canvas.drawOval(aspa1, borde('aspas', 1.8));
    canvas.restore();
    canvas.save();
    canvas.translate(230, 182);
    canvas.rotate(-0.12);
    final aspa2 = Rect.fromCenter(center: Offset.zero, width: 13, height: 72);
    canvas.drawOval(aspa2, fill('aspas'));
    canvas.drawOval(aspa2, borde('aspas', 1.8));
    canvas.restore();
    final tapa = RRect.fromRectAndRadius(
        const Rect.fromLTWH(226, 121, 16, 28), const Radius.circular(6));
    canvas.drawRRect(tapa, fill('aspas', c.superficie));
    canvas.drawRRect(tapa, borde('aspas', 1.8));

    for (final p in partesVentilador) {
      final sel = p.id == elegida;
      canvas.drawCircle(p.pieza, sel ? 3.4 : 2.6,
          Paint()..color = sel ? acento : c.textoTerciario);
    }
  }

  @override
  bool shouldRepaint(_PintorVentilador old) =>
      old.elegida != elegida || old.colores != colores;
}
