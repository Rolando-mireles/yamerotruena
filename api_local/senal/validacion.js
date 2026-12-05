const { validacion: LIMITES } = require('../config');
const { aDb, redondear } = require('../utilidades/matematicas');

function revisarDuracion(wav, errores, advertencias) {
  const duracion = redondear(wav.duracionSegundos);

  if (wav.duracionSegundos < LIMITES.DURACION_MINIMA_S) {
    errores.push(
      `audio demasiado corto (${duracion} s). Mínimo ${LIMITES.DURACION_MINIMA_S} s`
    );
  } else if (wav.duracionSegundos < LIMITES.DURACION_RECOMENDADA_S) {
    advertencias.push(
      `audio corto (${duracion} s). se recomiendan al menos ${LIMITES.DURACION_RECOMENDADA_S} s`
    );
  }
}

function revisarFrecuenciaMuestreo(wav, errores) {
  if (wav.frecuenciaMuestreo < LIMITES.FS_MINIMA_HZ) {
    errores.push(`frecuencia de muestreo muy baja (${wav.frecuenciaMuestreo} Hz)`);
  }
}

function revisarMuestrasInvalidas(stats, errores) {
  if (stats.invalidas > 0) {
    errores.push(`Hay ${stats.invalidas} muestras invalidas (NaN/Infinito)`);
  }
}

function revisarNivel(stats, errores, advertencias) {
  if (stats.pico < LIMITES.PICO_MINIMO) {
    errores.push('el audio esta en silencio (micrófono apagado o sin señal)');
  } else if (aDb(stats.rms) < LIMITES.NIVEL_BAJO_DBFS) {
    advertencias.push('señal muy debil: acerca el telefono al ventilador');
  }
}

function revisarSaturacion(stats, advertencias) {
  if (stats.saturadasPct > LIMITES.CLIPPING_MAXIMO_PCT) {
    advertencias.push(
      `Saturacion detectada (${redondear(stats.saturadasPct)}% de las muestras): ` +
        'alejar un poco el teléfono'
    );
  }
}

function revisarOffsetDC(stats, advertencias) {
  if (Math.abs(stats.offsetDC) > LIMITES.OFFSET_DC_MAXIMO) {
    advertencias.push('offset DC alto (se corrigi automaticamente)');
  }
}

function validar(wav, statsOriginal) {
  const errores = [];
  const advertencias = [];

  if (wav.totalFrames === 0) {
    errores.push('El audio no contiene muestras');
    return { valido: false, errores, advertencias };
  }

  revisarDuracion(wav, errores, advertencias);
  revisarFrecuenciaMuestreo(wav, errores);
  revisarMuestrasInvalidas(statsOriginal, errores);
  revisarNivel(statsOriginal, errores, advertencias);
  revisarSaturacion(statsOriginal, advertencias);
  revisarOffsetDC(statsOriginal, advertencias);

  return { valido: errores.length === 0, errores, advertencias };
}

module.exports = { validar };