const { calcularEspectroPromedio } = require('./espectro');
const { mediana } = require('./filtros');
const { redondear } = require('../utilidades/matematicas');

const PUNTOS_ESPECTRO = 90;
const PISO_DB = -70;

function espectroLogaritmico(senal, fs) {
  const tamFft = fs >= 32000 ? 8192 : 4096;
  const { amplitudes: A, resolucionHz: res } = calcularEspectroPromedio(senal, fs, tamFft);
  const desde = 30;
  const hasta = Math.min(10000, (fs / 2) * 0.95);
  const hz = [];
  const amp = [];
  for (let i = 0; i < PUNTOS_ESPECTRO; i++) {
    const f0 = desde * (hasta / desde) ** (i / PUNTOS_ESPECTRO);
    const f1 = desde * (hasta / desde) ** ((i + 1) / PUNTOS_ESPECTRO);
    const k0 = Math.max(1, Math.floor(f0 / res));
    const k1 = Math.min(A.length - 1, Math.max(k0, Math.ceil(f1 / res) - 1));
    let m = 0;
    for (let k = k0; k <= k1; k++) m = Math.max(m, A[k]);
    hz.push(redondear(Math.sqrt(f0 * f1), 1));
    amp.push(m);
  }
  const max = Math.max(...amp) || 1;
  const db = amp.map((a) => redondear(Math.max(PISO_DB, 20 * Math.log10((a + 1e-12) / max)), 1));
  return { hz, db };
}

function nivelEnElTiempo(senal, fs) {
  const duracion = senal.length / fs;
  const pasoS = Math.min(0.3, Math.max(0.1, duracion / 100));
  const n = Math.max(1, Math.round(pasoS * fs));
  const rmsDb = [];
  const picoDb = [];
  for (let i = 0; i + n <= senal.length; i += n) {
    let s = 0; let p = 0;
    for (let j = i; j < i + n; j++) {
      const v = senal[j];
      s += v * v;
      if (Math.abs(v) > p) p = Math.abs(v);
    }
    rmsDb.push(20 * Math.log10(Math.sqrt(s / n) + 1e-12));
    picoDb.push(20 * Math.log10(p + 1e-12));
  }
  const ref = mediana(rmsDb);
  const rel = (v) => redondear(Math.max(-40, Math.min(40, v - ref)), 1);
  return { pasoS: redondear(pasoS, 3), rmsDb: rmsDb.map(rel), picoDb: picoDb.map(rel) };
}

function construirGraficas(original, util, fs) {
  try {
    return {
      espectro: espectroLogaritmico(original, fs),
      nivel: nivelEnElTiempo(util, fs),
    };
  } catch (e) {
    return null;
  }
}

module.exports = { construirGraficas };
