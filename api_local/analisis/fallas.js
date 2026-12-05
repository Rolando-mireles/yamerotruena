const { calcularEspectroPromedio } = require('./espectro');
const { lineasTonales, ventanas } = require('./huella');
const {
  pasoAlto, pasaBanda, envolvente, energiaPorBloques, mediana, aDbPotencia,
} = require('./filtros');
const { fft } = require('./fft');
const { redondear } = require('../utilidades/matematicas');

const BANDAS_IMPACTO = [[1000, 3000], [2000, 5000], [3000, 8000], [5000, 10000]];

function curtosis(x) {
  const n = x.length;
  let m = 0;
  for (let i = 0; i < n; i++) m += x[i];
  m /= n;
  let v = 0; let c = 0;
  for (let i = 0; i < n; i++) { const d = x[i] - m; v += d * d; c += d * d * d * d; }
  v /= n;
  return v > 0 ? c / n / (v * v) : 0;
}

function impactosPeriodicos(banda, fs) {
  const env = envolvente(banda, fs, 2000);
  const x = env.senal;
  let media = 0;
  for (let i = 0; i < x.length; i++) media += x[i];
  media /= x.length || 1;
  const centrada = new Float32Array(x.length);
  for (let i = 0; i < x.length; i++) centrada[i] = x[i] - media;
  if (centrada.length < 256 || media <= 0) return null;
  const e = calcularEspectroPromedio(centrada, env.fs, Math.min(1024, 2 ** Math.floor(Math.log2(centrada.length))));
  const { amplitudes: A, resolucionHz: res } = e;
  const k0 = Math.max(1, Math.ceil(5 / res)); const k1 = Math.min(A.length - 2, Math.floor(500 / res));
  let kMax = k0;
  for (let k = k0; k <= k1; k++) if (A[k] > A[kMax]) kMax = k;
  const med = mediana(Array.from(A.subarray(k0, k1 + 1))) || 1e-12;
  let armonicos = 0;
  for (let h = 2; h <= 5; h++) {
    const c = h * kMax;
    if (c > k1) break;
    const tol = Math.max(2, Math.round(c * 0.015));
    let m = 0;
    for (let k = c - tol; k <= c + tol; k++) if (A[k] > m) m = A[k];
    if (m >= med * 3) armonicos++;
  }
  return {
    frecuenciaHz: kMax * res,
    prominenciaDb: 20 * Math.log10(A[kMax] / med),
    armonicos,
    curtosis: curtosis(banda),
  };
}

function modulacionDeGiro(segmento, fs) {
  const banda = pasaBanda(segmento, fs, 400, Math.min(1800, fs * 0.45));
  const env = envolvente(banda, fs, 400);
  const x = env.senal;
  const n = x.length;
  if (n < 64) return null;
  let media = 0;
  for (let i = 0; i < n; i++) media += x[i];
  media /= n;
  if (media <= 0) return null;
  const tam = 2048;
  const re = new Float64Array(tam); const im = new Float64Array(tam);
  let sumaVentana = 0;
  for (let i = 0; i < Math.min(n, tam); i++) {
    const w = 0.5 - 0.5 * Math.cos((2 * Math.PI * i) / Math.min(n, tam));
    re[i] = (x[i] - media) * w;
    sumaVentana += w;
  }
  fft(re, im);
  const res = env.fs / tam;
  const amp = (k) => (2 * Math.hypot(re[k], im[k])) / sumaVentana;
  const k0 = Math.ceil(4 / res); const k1 = Math.floor(40 / res);
  let kMax = k0;
  for (let k = k0; k <= k1; k++) if (amp(k) > amp(kMax)) kMax = k;
  const fondo = [];
  for (let k = Math.ceil(2 / res); k <= Math.floor(80 / res); k++) {
    if (Math.abs(k - kMax) > 3) fondo.push(amp(k));
  }
  const med = mediana(fondo) || 1e-12;
  return {
    frecuenciaHz: kMax * res,
    profundidad: amp(kMax) / media,
    prominenciaDb: 20 * Math.log10(amp(kMax) / med),
  };
}

function golpesSueltos(segmento, fs) {
  const agudo = pasoAlto(segmento, fs, 700);
  const e = energiaPorBloques(agudo, fs, 2);
  const n = e.length;
  if (n < 60) return { porSegundo: 0, irregularidad: 0, intensidadDb: 0 };
  const bloque = 50;
  const fondo = new Float64Array(n);
  for (let b = 0; b < n; b += bloque) {
    const m = mediana(Array.from(e.subarray(b, Math.min(n, b + bloque))));
    for (let i = b; i < Math.min(n, b + bloque); i++) fondo[i] = m;
  }
  const instantes = []; const intensidades = [];
  for (let i = 1; i < n - 1; i++) {
    const r = e[i] / (fondo[i] + 1e-20);
    if (r >= 6 && e[i] >= e[i - 1] && e[i] >= e[i + 1]) {
      if (instantes.length && i - instantes[instantes.length - 1] < 8) continue;
      instantes.push(i);
      intensidades.push(10 * Math.log10(r));
    }
  }
  const duracion = (n * 2) / 1000;
  const intervalos = instantes.slice(1).map((v, i) => v - instantes[i]);
  let irregularidad = 0;
  if (intervalos.length >= 2) {
    const m = intervalos.reduce((s, v) => s + v, 0) / intervalos.length;
    const sd = Math.sqrt(intervalos.reduce((s, v) => s + (v - m) ** 2, 0) / intervalos.length);
    irregularidad = m > 0 ? sd / m : 0;
  }
  return {
    porSegundo: instantes.length / duracion,
    irregularidad,
    intensidadDb: intensidades.length ? mediana(intensidades) : 0,
  };
}

function agudosYChirrido(segmento, fs) {
  const e = calcularEspectroPromedio(segmento, fs, 4096);
  const { amplitudes: A, resolucionHz: res } = e;
  const techo = Math.min(9000, fs * 0.45);
  const energia = (d, h) => {
    let s = 0;
    for (let k = Math.max(1, Math.floor(d / res)); k <= Math.min(A.length - 1, Math.floor(h / res)); k++) s += A[k] * A[k];
    return s;
  };
  const lineas = lineasTonales(A, res, 1500, techo, 10);
  const chirrido = lineas[0] || null;
  return {
    relacionAgudosDb: aDbPotencia(energia(3000, techo)) - aDbPotencia(energia(100, 3000)),
    chirridoHz: chirrido ? chirrido.frecuenciaHz : null,
    chirridoDb: chirrido ? chirrido.prominenciaDb : 0,
  };
}

function dentroDe(t0, t1, intervalos) {
  return intervalos.some(([a, b]) => t0 < b && t1 > a && (Math.min(t1, b) - Math.max(t0, a)) > 0.5 * (t1 - t0));
}

function proporcion(lista, condicion) {
  return lista.length ? lista.filter(condicion).length / lista.length : 0;
}

const parecida = (f, g, tol) => f !== null && g !== null && Math.abs(f - g) <= tol * Math.max(f, g);

function analizarFallas(util, fs, huella) {
  const lista = ventanas(util.length, fs, 2, 1);
  const contaminadas = huella?._contaminadas || [];
  const bandas = BANDAS_IMPACTO
    .map(([d, h]) => [d, Math.min(h, fs * 0.45)])
    .filter(([d, h]) => h - d >= 800);
  let bandaImpactos = null; let mejorCurtosis = -1; let rango = null;
  for (const [d, h] of bandas) {
    const filtrada = pasaBanda(util, fs, d, h);
    const k = curtosis(filtrada);
    if (k > mejorCurtosis) { mejorCurtosis = k; bandaImpactos = filtrada; rango = [d, h]; }
  }
  const filas = [];
  for (const [a, b] of lista) {
    const t0 = a / fs; const t1 = b / fs;
    const segmento = util.subarray(a, b);
    const env = bandaImpactos ? impactosPeriodicos(bandaImpactos.subarray(a, b), fs) : null;
    filas.push({
      contaminada: dentroDe(t0, t1, contaminadas),
      env,
      mod: modulacionDeGiro(segmento, fs),
      golpes: golpesSueltos(segmento, fs),
      agudos: agudosYChirrido(segmento, fs),
    });
  }
  const limpias = filas.filter((f) => !f.contaminada);
  const usar = limpias.length >= 2 ? limpias : filas;

  const envs = usar.map((f) => f.env).filter(Boolean);
  const freqEnvMed = mediana(envs.map((e) => e.frecuenciaHz));
  const rodamiento = {
    prominenciaDb: mediana(envs.map((e) => e.prominenciaDb)),
    frecuenciaHz: envs.length ? freqEnvMed : null,
    armonicos: mediana(envs.map((e) => e.armonicos)),
    curtosisBanda: mediana(envs.map((e) => e.curtosis)),
    bandaHz: rango,
    consistencia: proporcion(envs, (e) => e.prominenciaDb >= 12 && e.armonicos >= 1
      && parecida(e.frecuenciaHz, freqEnvMed, 0.04)),
  };

  const mods = usar.map((f) => f.mod).filter(Boolean);
  const freqModMed = mediana(mods.map((m) => m.frecuenciaHz));
  const desbalanceo = {
    profundidad: mediana(mods.map((m) => m.profundidad)),
    prominenciaDb: mediana(mods.map((m) => m.prominenciaDb)),
    frecuenciaHz: mods.length ? freqModMed : null,
    consistencia: proporcion(mods, (m) => m.profundidad >= 0.05 && m.prominenciaDb >= 8
      && parecida(m.frecuenciaHz, freqModMed, 0.06)),
  };

  const golpes = usar.map((f) => f.golpes);
  const holgura = {
    porSegundo: mediana(golpes.map((g) => g.porSegundo)),
    irregularidad: mediana(golpes.map((g) => g.irregularidad)),
    intensidadDb: mediana(golpes.map((g) => g.intensidadDb)),
    consistencia: proporcion(golpes, (g) => g.porSegundo >= 1.5 && g.irregularidad >= 0.35),
  };

  const ag = usar.map((f) => f.agudos);
  const conChirrido = ag.filter((x) => x.chirridoHz !== null);
  const chirridoMed = mediana(conChirrido.map((x) => x.chirridoHz));
  const desgaste = {
    relacionAgudosDb: mediana(ag.map((x) => x.relacionAgudosDb)),
    chirridoHz: conChirrido.length >= Math.ceil(ag.length / 2) ? chirridoMed : null,
    chirridoDb: mediana(ag.map((x) => x.chirridoDb)),
    consistencia: proporcion(ag, (x) => x.chirridoDb >= 12 && parecida(x.chirridoHz, chirridoMed, 0.04)),
  };

  return {
    segmentos: filas.length,
    segmentosUsados: usar.length,
    rodamiento: redondearTodo(rodamiento),
    desbalanceo: redondearTodo(desbalanceo),
    holgura: redondearTodo(holgura),
    desgaste: redondearTodo(desgaste),
  };
}

function redondearTodo(obj) {
  const r = {};
  for (const [k, v] of Object.entries(obj)) r[k] = typeof v === 'number' ? redondear(v, 3) : v;
  return r;
}

module.exports = { analizarFallas };
