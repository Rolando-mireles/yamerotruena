import 'almacen_local.dart';

enum CalidadAudio { estandar, alta, maxima }

extension CalidadAudioDatos on CalidadAudio {
  String get etiqueta => switch (this) {
        CalidadAudio.estandar => 'Estándar',
        CalidadAudio.alta => 'Alta',
        CalidadAudio.maxima => 'Máxima',
      };

  int get frecuenciaHz => switch (this) {
        CalidadAudio.estandar => 22050,
        CalidadAudio.alta => 44100,
        CalidadAudio.maxima => 48000,
      };

  String get descripcion => switch (this) {
        CalidadAudio.estandar => '22 kHz · envío más rápido',
        CalidadAudio.alta => '44,1 kHz · recomendada',
        CalidadAudio.maxima => '48 kHz · más detalle en agudos',
      };
}

class Preferencias {
  static const _clave = 'preferencias';

  static CalidadAudio calidadAudio = CalidadAudio.alta;

  static bool avisosActivos = true;
  static bool avisoFallas = true;
  static bool avisoMantenimiento = true;
  static bool avisoConsejos = false;
  static bool permisoAvisosPedido = false;

  static bool bienvenidaVista = false;

  static Future<void> inicializar() async {
    final d = await AlmacenLocal.leer(_clave);
    if (d == null) return;
    calidadAudio = CalidadAudio.values.firstWhere(
      (c) => c.name == d['calidadAudio'],
      orElse: () => CalidadAudio.alta,
    );
    avisosActivos = d['avisosActivos'] != false;
    avisoFallas = d['avisoFallas'] != false;
    avisoMantenimiento = d['avisoMantenimiento'] != false;
    avisoConsejos = d['avisoConsejos'] == true;
    permisoAvisosPedido = d['permisoAvisosPedido'] == true;
    bienvenidaVista = d['bienvenidaVista'] == true;
  }

  static Future<void> guardar() => AlmacenLocal.escribir(_clave, {
        'calidadAudio': calidadAudio.name,
        'avisosActivos': avisosActivos,
        'avisoFallas': avisoFallas,
        'avisoMantenimiento': avisoMantenimiento,
        'avisoConsejos': avisoConsejos,
        'permisoAvisosPedido': permisoAvisosPedido,
        'bienvenidaVista': bienvenidaVista,
      });
}
