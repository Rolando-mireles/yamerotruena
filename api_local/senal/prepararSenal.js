const { leerWav, nombreFormato } = require('../wav/leerWav');
const { aMono } = require('./mono');
const { estadisticas } = require('./estadisticas');
const { quitarOffsetDC, normalizarPico } = require('./normalizacion');
const { validar } = require('./validacion');
const { aDb, redondear } = require('../utilidades/matematicas');

function construirResumen({ wav, validacion, statsOriginal, statsNormalizada, ganancia }) {
  return {
    valido: validacion.valido,
    errores: validacion.errores,
    advertencias: validacion.advertencias,

    formato: {
      tipo: nombreFormato(wav.formato, wav.bitsPorMuestra),
      canalesOriginales: wav.canales,
      convertidoAMono: wav.canales > 1,
      frecuenciaMuestreoHz: wav.frecuenciaMuestreo,
    },

    duracionSegundos: redondear(wav.duracionSegundos, 3),
    totalMuestras: wav.totalFrames,

    original: {
      picoDbfs: redondear(aDb(statsOriginal.pico)),
      rmsDbfs: redondear(aDb(statsOriginal.rms)),
      offsetDC: redondear(statsOriginal.offsetDC, 5),
      saturadasPct: redondear(statsOriginal.saturadasPct),
    },

    normalizada: {
      picoDbfs: redondear(aDb(statsNormalizada.pico)),
      rmsDbfs: redondear(aDb(statsNormalizada.rms)),
      offsetDC: redondear(statsNormalizada.offsetDC, 5),
      gananciaAplicada: redondear(ganancia, 3),
    },
  };
}

function prepararSenal(buffer) {

  const wav = leerWav(buffer);

  const mono = aMono(wav.datosCanales);

  const statsOriginal = estadisticas(mono);

  const sinDC = quitarOffsetDC(mono, statsOriginal.offsetDC);
  const { senal: senalNormalizada, ganancia } = normalizarPico(sinDC, 1.0);
  const statsNormalizada = estadisticas(senalNormalizada);

  const validacion = validar(wav, statsOriginal);

  return {
    senalNormalizada,
    frecuenciaMuestreo: wav.frecuenciaMuestreo,
    resumen: construirResumen({
      wav, validacion, statsOriginal, statsNormalizada, ganancia,
    }),
  };
}

module.exports = { prepararSenal };