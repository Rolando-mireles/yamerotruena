const { analisis: CFG } = require('../config');
const { fft } = require('./fft');
const { aDb, redondear } = require('../utilidades/matematicas');

const TAMANO_MINIMO_FFT = 64;

function potenciaDeDosMenorOIgual(n) {
  let p = 1;
  while (p * 2 <= n) p *= 2;
  return p;
}

function crearVentanaHann(n) {
  const ventana = new Float64Array(n);
  for (let i = 0; i < n; i++) {
    ventana[i] = 0.5 - 0.5 * Math.cos((2 * Math.PI * i) / n);
  }
  return ventana;
}

function calcularEspectroPromedio(senal, frecuenciaMuestreo, tamanoFft = CFG.TAMANO_FFT) {
  const tamano = Math.min(
    tamanoFft,
    potenciaDeDosMenorOIgual(senal.length)
  );
  if (tamano < TAMANO_MINIMO_FFT) {
    throw new Error('La señal es demasiado corta para calcular el espectro');
  }

  const ventana = crearVentanaHann(tamano);
  let sumaVentana = 0;
  for (let i = 0; i < tamano; i++) sumaVentana += ventana[i];

  const salto = Math.max(1, Math.floor(tamano * (1 - CFG.SOLAPE_FFT)));
  const mitad = tamano / 2;
  const potencia = new Float64Array(mitad + 1);
  const re = new Float64Array(tamano);
  const im = new Float64Array(tamano);
  let segmentos = 0;

  for (let inicio = 0; inicio + tamano <= senal.length; inicio += salto) {
    for (let i = 0; i < tamano; i++) {
      re[i] = senal[inicio + i] * ventana[i];
      im[i] = 0;
    }
    fft(re, im);
    for (let k = 0; k <= mitad; k++) {
      potencia[k] += re[k] * re[k] + im[k] * im[k];
    }
    segmentos++;
  }

  const amplitudes = new Float64Array(mitad + 1);
  for (let k = 0; k <= mitad; k++) {
    amplitudes[k] = (2 * Math.sqrt(potencia[k] / segmentos)) / sumaVentana;
  }

  return {
    amplitudes,
    resolucionHz: frecuenciaMuestreo / tamano,
    tamanoFft: tamano,
    segmentos,
  };
}

function interpolarPico(amplitudes, k, resolucionHz) {
  const epsilon = 1e-12;
  const a = Math.log(amplitudes[k - 1] + epsilon);
  const b = Math.log(amplitudes[k] + epsilon);
  const c = Math.log(amplitudes[k + 1] + epsilon);

  const denominador = a - 2 * b + c;
  const desplazamiento = denominador === 0 ? 0 : (0.5 * (a - c)) / denominador;

  return {
    frecuenciaHz: redondear((k + desplazamiento) * resolucionHz, 1),
    amplitud: redondear(amplitudes[k], 4),
    amplitudDb: redondear(aDb(amplitudes[k]), 1),
  };
}

function buscarPicos(amplitudes, resolucionHz, opciones = {}) {
  const {
    frecuenciaMinimaHz = CFG.FRECUENCIA_MINIMA_HZ,
    frecuenciaMaximaHz = Infinity,
    cantidad = CFG.PICOS_A_DEVOLVER,
    separacionMinimaHz = CFG.SEPARACION_MINIMA_HZ,
    rangoDb = CFG.PICOS_RANGO_DB,
  } = opciones;

  const kMinimo = Math.max(1, Math.ceil(frecuenciaMinimaHz / resolucionHz));
  const kMaximo = Math.min(
    amplitudes.length - 2,
    Math.floor(frecuenciaMaximaHz / resolucionHz)
  );
  const candidatos = [];

  for (let k = kMinimo; k <= kMaximo; k++) {
    const a = amplitudes[k];
    if (a > amplitudes[k - 1] && a >= amplitudes[k + 1]) candidatos.push(k);
  }

  candidatos.sort((x, y) => amplitudes[y] - amplitudes[x]);

  const amplitudMaxima = candidatos.length > 0 ? amplitudes[candidatos[0]] : 0;
  const umbral = amplitudMaxima * Math.pow(10, -rangoDb / 20);

  const separacionBins = Math.max(1, Math.ceil(separacionMinimaHz / resolucionHz));
  const elegidos = [];

  for (const k of candidatos) {
    if (elegidos.length >= cantidad) break;
    if (amplitudes[k] < umbral) break;
    const lejosDeLosDemas = elegidos.every((e) => Math.abs(e - k) >= separacionBins);
    if (lejosDeLosDemas) elegidos.push(k);
  }

  return elegidos.map((k) => interpolarPico(amplitudes, k, resolucionHz));
}

function calcularCentroide(amplitudes, resolucionHz) {
  let numerador = 0;
  let denominador = 0;

  for (let k = 1; k < amplitudes.length; k++) {
    const potencia = amplitudes[k] * amplitudes[k];
    numerador += k * resolucionHz * potencia;
    denominador += potencia;
  }
  return denominador > 0 ? numerador / denominador : 0;
}

function calcularBandas(amplitudes, resolucionHz) {
  const energiaPorBanda = CFG.BANDAS.map(() => 0);
  let energiaTotal = 0;

  for (let k = 1; k < amplitudes.length; k++) {
    const frecuencia = k * resolucionHz;
    if (frecuencia < CFG.FRECUENCIA_MINIMA_HZ) continue;

    const potencia = amplitudes[k] * amplitudes[k];
    energiaTotal += potencia;

    CFG.BANDAS.forEach((banda, indice) => {
      if (frecuencia >= banda.desde && frecuencia < banda.hasta) {
        energiaPorBanda[indice] += potencia;
      }
    });
  }

  return CFG.BANDAS.map((banda, indice) => ({
    nombre: banda.nombre,
    desdeHz: banda.desde,
    hastaHz: banda.hasta,
    porcentaje: redondear(
      energiaTotal > 0 ? (energiaPorBanda[indice] / energiaTotal) * 100 : 0,
      1
    ),
  }));
}

function analizarEspectro(senal, frecuenciaMuestreo) {
  const { amplitudes, resolucionHz, tamanoFft, segmentos } =
    calcularEspectroPromedio(senal, frecuenciaMuestreo);

  const picos = buscarPicos(amplitudes, resolucionHz);

  return {
    tamanoFft,
    segmentos,
    resolucionHz: redondear(resolucionHz, 2),
    frecuenciaDominanteHz: picos.length > 0 ? picos[0].frecuenciaHz : null,
    picos,
    centroideHz: redondear(calcularCentroide(amplitudes, resolucionHz), 1),
    bandas: calcularBandas(amplitudes, resolucionHz),
  };
}

module.exports = { analizarEspectro, calcularEspectroPromedio, buscarPicos };