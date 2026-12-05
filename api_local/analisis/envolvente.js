const { envolvente: CFG } = require('../config');
const { fft, ifft } = require('./fft');
const { calcularEspectroPromedio, buscarPicos } = require('./espectro');
const { aDb, redondear } = require('../utilidades/matematicas');

function recortarCentro(senal, frecuenciaMuestreo, maxSegundos) {
  const maximo = Math.floor(frecuenciaMuestreo * maxSegundos);
  if (senal.length <= maximo) return senal;

  const inicio = Math.floor((senal.length - maximo) / 2);
  return senal.subarray(inicio, inicio + maximo);
}

function potenciaDeDosMayorOIgual(n) {
  let p = 1;
  while (p < n) p *= 2;
  return p;
}

function transformarSenal(senal) {
  const tamano = potenciaDeDosMayorOIgual(senal.length);
  const re = new Float64Array(tamano);
  const im = new Float64Array(tamano);
  re.set(senal);
  fft(re, im);
  return { re, im, tamano };
}

function ajustarBandas(frecuenciaMuestreo) {
  const limite = (frecuenciaMuestreo / 2) * CFG.MARGEN_NYQUIST;
  const bandas = [];

  for (const [desde, hasta] of CFG.BANDAS_HZ) {
    const hastaAjustado = Math.min(hasta, limite);
    if (hastaAjustado - desde >= CFG.ANCHO_MINIMO_BANDA_HZ) {
      bandas.push([desde, hastaAjustado]);
    }
  }
  return bandas;
}

function obtenerSenalAnalitica(espectro, frecuenciaMuestreo, desde, hasta) {
  const { re: reOriginal, im: imOriginal, tamano } = espectro;
  const re = new Float64Array(tamano);
  const im = new Float64Array(tamano);
  const hercios = frecuenciaMuestreo / tamano;

  const kDesde = Math.ceil(desde / hercios);
  const kHasta = Math.min(Math.floor(hasta / hercios), tamano / 2 - 1);

  for (let k = kDesde; k <= kHasta; k++) {
    re[k] = 2 * reOriginal[k];
    im[k] = 2 * imOriginal[k];
  }

  ifft(re, im);
  return { re, im };
}

function calcularCurtosis(valores, n) {
  let suma = 0;
  for (let i = 0; i < n; i++) suma += valores[i];
  const media = suma / n;

  let sumaVarianza = 0;
  let sumaCuarta = 0;
  for (let i = 0; i < n; i++) {
    const d = valores[i] - media;
    sumaVarianza += d * d;
    sumaCuarta += d * d * d * d;
  }
  const varianza = sumaVarianza / n;
  return varianza > 0 ? sumaCuarta / n / (varianza * varianza) : 0;
}

function calcularRms(valores, n) {
  let suma = 0;
  for (let i = 0; i < n; i++) suma += valores[i] * valores[i];
  return Math.sqrt(suma / n);
}

function elegirMejorBanda(espectro, frecuenciaMuestreo, n, rmsSenal) {
  const bandas = ajustarBandas(frecuenciaMuestreo);
  const energiaMinima = rmsSenal * CFG.ENERGIA_MINIMA_RELATIVA;
  let mejor = null;

  for (const [desde, hasta] of bandas) {
    const analitica = obtenerSenalAnalitica(espectro, frecuenciaMuestreo, desde, hasta);
    if (calcularRms(analitica.re, n) < energiaMinima) continue;

    const curtosis = calcularCurtosis(analitica.re, n);

    if (!mejor || curtosis > mejor.curtosis) {
      mejor = { desde, hasta, curtosis, analitica };
    }
  }
  return mejor;
}

function calcularEnvolvente(analitica, n) {
  const envolvente = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    envolvente[i] = Math.hypot(analitica.re[i], analitica.im[i]);
  }
  return envolvente;
}

function reducirFrecuenciaMuestreo(senal, frecuenciaMuestreo, objetivoHz) {
  const factor = Math.max(1, Math.floor(frecuenciaMuestreo / objetivoHz));
  const total = Math.floor(senal.length / factor);
  const salida = new Float64Array(total);

  for (let i = 0; i < total; i++) {
    let suma = 0;
    for (let j = 0; j < factor; j++) suma += senal[i * factor + j];
    salida[i] = suma / factor;
  }
  return { senal: salida, frecuenciaMuestreo: frecuenciaMuestreo / factor };
}

function calcularMedia(senal) {
  let suma = 0;
  for (let i = 0; i < senal.length; i++) suma += senal[i];
  return suma / senal.length;
}

function quitarMedia(senal) {
  const media = calcularMedia(senal);

  const salida = new Float64Array(senal.length);
  for (let i = 0; i < senal.length; i++) salida[i] = senal[i] - media;
  return salida;
}

function medianaEnRango(amplitudes, kDesde, kHasta) {
  const valores = Array.from(amplitudes.slice(kDesde, kHasta + 1)).sort((a, b) => a - b);
  return valores.length > 0 ? valores[Math.floor(valores.length / 2)] : 0;
}

function maximoCerca(amplitudes, centro, tolerancia) {
  const desde = Math.max(0, Math.round(centro - tolerancia));
  const hasta = Math.min(amplitudes.length - 1, Math.round(centro + tolerancia));
  let maximo = 0;
  for (let k = desde; k <= hasta; k++) {
    if (amplitudes[k] > maximo) maximo = amplitudes[k];
  }
  return maximo;
}

function contarArmonicos(amplitudes, resolucionHz, fundamentalHz, mediana) {
  let encontrados = 0;

  for (let h = 2; h <= CFG.ARMONICOS_A_BUSCAR + 1; h++) {
    const frecuencia = h * fundamentalHz;
    if (frecuencia > CFG.FRECUENCIA_MAXIMA_HZ) break;

    const centroBin = frecuencia / resolucionHz;
    const toleranciaBins = Math.max(2, (frecuencia * 0.015) / resolucionHz);
    if (maximoCerca(amplitudes, centroBin, toleranciaBins) >= mediana * 2) {
      encontrados++;
    }
  }
  return encontrados;
}

function analizarEnvolvente(senal, frecuenciaMuestreo) {
  const segmento = recortarCentro(senal, frecuenciaMuestreo, CFG.MAX_SEGUNDOS);
  const n = segmento.length;

  const espectroCompleto = transformarSenal(segmento);
  const mejor = elegirMejorBanda(
    espectroCompleto, frecuenciaMuestreo, n, calcularRms(segmento, n)
  );
  if (!mejor) return null;

  const envolventeCompleta = calcularEnvolvente(mejor.analitica, n);
  const reducida = reducirFrecuenciaMuestreo(
    envolventeCompleta, frecuenciaMuestreo, CFG.FS_ENVOLVENTE_HZ
  );
  const nivelMedio = calcularMedia(reducida.senal);
  const envolvente = quitarMedia(reducida.senal);

  const { amplitudes, resolucionHz, segmentos } = calcularEspectroPromedio(
    envolvente, reducida.frecuenciaMuestreo, CFG.TAMANO_FFT
  );

  const picos = buscarPicos(amplitudes, resolucionHz, {
    frecuenciaMinimaHz: CFG.FRECUENCIA_MINIMA_HZ,
    frecuenciaMaximaHz: CFG.FRECUENCIA_MAXIMA_HZ,
    cantidad: CFG.PICOS_A_DEVOLVER,
    separacionMinimaHz: CFG.SEPARACION_MINIMA_HZ,
    rangoDb: CFG.PICOS_RANGO_DB,
  });

  const kDesde = Math.max(1, Math.ceil(CFG.FRECUENCIA_MINIMA_HZ / resolucionHz));
  const kHasta = Math.min(
    amplitudes.length - 1,
    Math.floor(CFG.FRECUENCIA_MAXIMA_HZ / resolucionHz)
  );
  const mediana = medianaEnRango(amplitudes, kDesde, kHasta);

  let maximoRango = 0;
  for (let k = kDesde; k <= kHasta; k++) {
    if (amplitudes[k] > maximoRango) maximoRango = amplitudes[k];
  }
  const profundidad = nivelMedio > 0 ? maximoRango / nivelMedio : 0;
  const sinModulacion = profundidad < CFG.MODULACION_MINIMA;

  const dominante = !sinModulacion && picos.length > 0 ? picos[0] : null;

  return {
    bandaHz: [Math.round(mejor.desde), Math.round(mejor.hasta)],
    curtosisBanda: redondear(mejor.curtosis, 2),
    fsEnvolventeHz: Math.round(reducida.frecuenciaMuestreo),
    resolucionHz: redondear(resolucionHz, 2),
    segmentos,
    modulacionPct: redondear(profundidad * 100, 2),
    sinModulacion,
    frecuenciaDominanteHz: dominante ? dominante.frecuenciaHz : null,
    prominenciaDb: dominante && mediana > 0
      ? redondear(aDb(dominante.amplitud) - aDb(mediana), 1)
      : null,
    armonicosDetectados: dominante
      ? contarArmonicos(amplitudes, resolucionHz, dominante.frecuenciaHz, mediana)
      : 0,
    picos: sinModulacion ? [] : picos,
  };
}

module.exports = { analizarEnvolvente };