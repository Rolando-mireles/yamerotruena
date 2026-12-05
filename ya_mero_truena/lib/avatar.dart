import 'package:flutter/material.dart';

import 'almacen_local.dart';
import 'servicio_sesion.dart';
import 'tema/tema.dart';

class AnimalAvatar {
  final String id;
  final String nombre;
  final String emoji;
  final Color fondo;
  const AnimalAvatar(this.id, this.nombre, this.emoji, this.fondo);
}

const animalesAvatar = [
  AnimalAvatar('perro', 'Perro', '🐶', Color(0xFFFFE0B2)),
  AnimalAvatar('gato', 'Gato', '🐱', Color(0xFFFFF3C4)),
  AnimalAvatar('zorro', 'Zorro', '🦊', Color(0xFFFFD6C2)),
  AnimalAvatar('panda', 'Panda', '🐼', Color(0xFFDDF3E4)),
  AnimalAvatar('koala', 'Koala', '🐨', Color(0xFFDCE6F2)),
  AnimalAvatar('tigre', 'Tigre', '🐯', Color(0xFFFFE6A8)),
  AnimalAvatar('leon', 'León', '🦁', Color(0xFFFCE1B8)),
  AnimalAvatar('rana', 'Rana', '🐸', Color(0xFFD6F5C9)),
  AnimalAvatar('mono', 'Mono', '🐵', Color(0xFFEBDDCF)),
  AnimalAvatar('conejo', 'Conejo', '🐰', Color(0xFFF8DDEB)),
  AnimalAvatar('oso', 'Oso', '🐻', Color(0xFFE9D8C8)),
  AnimalAvatar('pinguino', 'Pingüino', '🐧', Color(0xFFD5EEF9)),
  AnimalAvatar('buho', 'Búho', '🦉', Color(0xFFE8E0D2)),
  AnimalAvatar('tortuga', 'Tortuga', '🐢', Color(0xFFD9F2DF)),
  AnimalAvatar('pulpo', 'Pulpo', '🐙', Color(0xFFF6D5DF)),
  AnimalAvatar('unicornio', 'Unicornio', '🦄', Color(0xFFE7DDF8)),
];

AnimalAvatar? animalPorId(String? id) {
  for (final a in animalesAvatar) {
    if (a.id == id) return a;
  }
  return null;
}

class ServicioAvatar {
  static const _clave = 'avatares';

  static final ValueNotifier<String?> elegido = ValueNotifier<String?>(null);

  static Map<String, dynamic> _porCuenta = {};

  static String? get _cuenta {
    final u = ServicioSesion.usuario.value;
    return u == null ? null : (u.id?.toString() ?? u.correo);
  }

  static Future<void> inicializar() async {
    _porCuenta = Map<String, dynamic>.from(await AlmacenLocal.leer(_clave) ?? {});
    _actualizar();
    ServicioSesion.usuario.addListener(_actualizar);
  }

  static void _actualizar() {
    final cuenta = _cuenta;
    elegido.value = cuenta == null ? null : _porCuenta[cuenta]?.toString();
  }

  static Future<void> elegir(String? id) async {
    final cuenta = _cuenta;
    if (cuenta == null) return;
    if (id == null) {
      _porCuenta.remove(cuenta);
    } else {
      _porCuenta[cuenta] = id;
    }
    elegido.value = id;
    await AlmacenLocal.escribir(_clave, _porCuenta);
  }
}

class AvatarUsuario extends StatelessWidget {
  final double tamano;

  final AnimalAvatar? animal;

  final String? iniciales;
  final bool usarElegido;

  const AvatarUsuario({
    super.key,
    this.tamano = 60,
    this.animal,
    this.iniciales,
    this.usarElegido = true,
  });

  @override
  Widget build(BuildContext context) {
    if (!usarElegido) return _dibujar(context, animal);
    return ValueListenableBuilder<String?>(
      valueListenable: ServicioAvatar.elegido,
      builder: (context, id, _) => _dibujar(context, animal ?? animalPorId(id)),
    );
  }

  Widget _dibujar(BuildContext context, AnimalAvatar? a) {
    final c = AppColores.de(context);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: tamano,
      height: tamano,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: a?.fondo ?? c.acentoSuave,
        shape: BoxShape.circle,
      ),
      child: a != null
          ? Text(
              a.emoji,
              style: TextStyle(fontSize: tamano * 0.56, height: 1.15),
            )
          : Text(
              iniciales ?? ServicioSesion.usuario.value?.iniciales ?? '?',
              style: TextStyle(
                color: c.acento,
                fontSize: tamano * 0.36,
                fontWeight: FontWeight.w600,
              ),
            ),
    );
  }
}
