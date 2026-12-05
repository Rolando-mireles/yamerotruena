const { calcularEspectroPromedio } = require('./espectro');
const {
  pasoBajo, pasoAlto, energiaPorBloques, rms, percentil, mediana, aDbPotencia,
} = require('./filtros');
const { redondear } = require('../utilidades/matematicas');

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));

function lineasTonales(amplitudes, resolucion, desdeHz, hastaHz, promMinDb) {
  const kDesde = Math.max(2, Math.ceil(desdeHz / resolucion));
  const kHasta = Math.min(amplitudes.length - 3, Math.floor(hastaHz / resolucion));
  const lineas = [];
  for (let k = kDesde; k <= kHasta; k++) {
    const a = amplitudes[k];
    if (!(a > amplitudes[k - 1] && a >= amplitudes[k + 1])) continue;
    const ancho = Math.max(12, Math.round(25 / resolucion));
    const vecinos = [];
    for (let j = k - ancho; j <= k + ancho; j++) {
      if (j < 1 || j >= amplitudes.length || Math.abs(j - k) <= 2) continue;
      vecinos.push(amplitudes[j]);
    }
    const med = Math.max(mediana(vecinos), a * 1e-6);
    const prom = 20 * Math.log10(a / med);
    if (prom >= promMinDb) lineas.push({ k, frecuenciaHz: k * resolucion, prominenciaDb: prom, amplitud: a });
  }
  return lineas.sort((x, y) => y.prominenciaDb - x.prominenciaDb);
}

function familiaArmonica(todas, resolucion) {
  let mejor = { f0Hz: null, armonicos: 0, prominencia: 0 };
  const maxAmp = todas.reduce((m, l) => Math.max(m, l.amplitud), 0);
  const lineas = todas.filter((l) => l.amplitud >= maxAmp * 0.003);
  const candidatos = lineas.filter((l) => l.frecuenciaHz >= 40 && l.frecuenciaHz <= 500).slice(0, 12);
  for (const c of candidatos) {
    let cuenta = 0; let suma = 0;
    for (let h = 1; h <= 10; h++) {
      const objetivo = h * c.frecuenciaHz;
      if (objetivo > 2000) break;
      const tol = Math.max(1.6 * resolucion, objetivo * 0.02);
      const l = lineas.find((x) => Math.abs(x.frecuenciaHz - objetivo) <= tol);
      if (l) { cuenta++; suma += l.prominenciaDb; }
    }
    const clara = cuenta >= 3;
    const mejorClara = mejor.armonicos >= 3;
    const gana = clara !== mejorClara
      ? clara
      : (clara
        ? suma > mejor.prominencia
        : cuenta > mejor.armonicos || (cuenta === mejor.armonicos && suma > mejor.prominencia));
    if (gana) {
      mejor = { f0Hz: c.frecuenciaHz, armonicos: cuenta, prominencia: suma };
    }
  }
  return mejor;
}

function perfilBandas(amplitudes, resolucion, bordes) {
  const perfil = [];
  for (let b = 0; b < bordes.length - 1; b++) {
    let e = 0;
    const k0 = Math.max(1, Math.floor(bordes[b] / resolucion));
    const k1 = Math.min(amplitudes.length - 1, Math.floor(bordes[b + 1] / resolucion));
    for (let k = k0; k < k1; k++) e += amplitudes[k] * amplitudes[k];
    perfil.push(aDbPotencia(e));
  }
  return perfil;
}

function energiaEnRango(amplitudes, resolucion, desde, hasta) {
  let e = 0;
  const k0 = Math.max(1, Math.floor(desde / resolucion));
  const k1 = Math.min(amplitudes.length - 1, Math.floor(hasta / resolucion));
  for (let k = k0; k <= k1; k++) e += amplitudes[k] * amplitudes[k];
  return e;
}

function planitud(amplitudes, resolucion, desde, hasta) {
  const k0 = Math.max(1, Math.floor(desde / resolucion));
  const k1 = Math.min(amplitudes.length - 1, Math.floor(hasta / resolucion));
  let sumaLog = 0; let suma = 0; let n = 0;
  for (let k = k0; k <= k1; k++) {
    const p = amplitudes[k] * amplitudes[k] + 1e-20;
    sumaLog += Math.log(p); suma += p; n++;
  }
  return n > 0 ? Math.exp(sumaLog / n) / (suma / n) : 0;
}

function centroide(amplitudes, resolucion, desde, hasta) {
  const k0 = Math.max(1, Math.floor(desde / resolucion));
  const k1 = Math.min(amplitudes.length - 1, Math.floor(hasta / resolucion));
  let num = 0; let den = 0;
  for (let k = k0; k <= k1; k++) {
    const p = amplitudes[k] * amplitudes[k];
    num += k * resolucion * p; den += p;
  }
  return den > 0 ? num / den : 0;
}

function ventanas(n, fs, seg, salto) {
  const largo = Math.min(n, Math.round(seg * fs));
  const paso = Math.max(1, Math.round(salto * fs));
  const lista = [];
  for (let i = 0; i + largo <= n; i += paso) lista.push([i, i + largo]);
  if (lista.length === 0) lista.push([0, n]);
  return lista;
}

function analizarHuella(original, util, fs) {
  const nyquist = fs / 2;
  const techo = Math.min(8000, nyquist * 0.95);

  const graveExtremo = pasoBajo(original, fs, 60);
  const rmsOriginal = rms(original);
  const vientoPct = rmsOriginal > 0 ? 100 * (rms(graveExtremo) / rmsOriginal) ** 2 : 0;
  const rmsUtil = rms(util);
  const nivelUtilDb = 20 * Math.log10((rmsUtil + 1e-12) / (rmsOriginal + 1e-12));

  const tamFft = fs >= 32000 ? 8192 : 4096;
  const esp = calcularEspectroPromedio(util, fs, tamFft);
  const { amplitudes: A, resolucionHz: res } = esp;
  const lineas = lineasTonales(A, res, 40, techo, 8);
  const familia = familiaArmonica(lineas, res);
  const energiaTotal = energiaEnRango(A, res, 60, nyquist);
  const lineaMax = lineas.filter((l) => l.frecuenciaHz >= 60)
    .reduce((m, l) => (!m || l.amplitud > m.amplitud ? l : m), null);
  const tonoPct = lineaMax && energiaTotal > 0
    ? (100 * energiaEnRango(A, res, lineaMax.frecuenciaHz - 3 * res, lineaMax.frecuenciaHz + 3 * res)) / energiaTotal
    : 0;
  const centroideHz = centroide(A, res, 60, techo);
  const planitudEsp = planitud(A, res, 150, techo);

  const bordes = [100, 150, 220, 330, 500, 750, 1100, 1600, 2400, 3500, 5000, techo];
  const lista = ventanas(util.length, fs, 1, 0.5);
  const perfiles = [];
  const lineasVentana = [];
  for (const [a, b] of lista) {
    const e = calcularEspectroPromedio(util.subarray(a, b), fs, 4096);
    perfiles.push(perfilBandas(e.amplitudes, e.resolucionHz, bordes));
    lineasVentana.push(lineasTonales(e.amplitudes, e.resolucionHz, 40, techo, 6));
  }
  const perfilMediano = bordes.slice(0, -1).map((_, i) => mediana(perfiles.map((p) => p[i])));
  const desviaciones = perfiles.map((p) => p.reduce((s, v, i) => s + Math.abs(v - perfilMediano[i]), 0) / p.length);
  const desviacionPerfilDb = mediana(desviaciones);
  const perfilTranquilo = bordes.slice(0, -1).map((_, i) => percentil(perfiles.map((p) => p[i]), 30));
  const subidas = perfiles.map((p) => p.map((v, i) => Math.max(0, v - perfilTranquilo[i]))
    .sort((a, b) => b - a).slice(0, 3).reduce((x, y) => x + y, 0) / 3);
  const contaminadas = subidas.map((d) => d > 4.5);

  const principales = lineas.slice(0, 8);
  let estabilidadLineas = 0;
  if (principales.length > 0) {
    const presencias = principales.map((l) => {
      const presentes = lineasVentana.filter((lv) => lv.some(
        (x) => Math.abs(x.frecuenciaHz - l.frecuenciaHz) <= Math.max(2.5 * (fs / 4096), l.frecuenciaHz * 0.02),
      )).length;
      return presentes / lineasVentana.length;
    });
    estabilidadLineas = presencias.reduce((s, v) => s + v, 0) / presencias.length;
  }
  const fuertes = lineasVentana.map((lv) => lv.filter((x) => x.prominenciaDb >= 10).map((x) => x.frecuenciaHz));
  const similitudes = [];
  for (let i = 1; i < fuertes.length; i++) {
    const a = fuertes[i - 1]; const b = fuertes[i];
    if (a.length === 0 && b.length === 0) continue;
    const comun = a.filter((f) => b.some((g) => Math.abs(f - g) <= Math.max(3 * (fs / 4096), f * 0.02))).length;
    similitudes.push(comun / Math.max(a.length, b.length));
  }
  const similitudLineas = similitudes.length ? mediana(similitudes) : 1;
  const lineasPorVentana = mediana(fuertes.map((f) => f.length));
  const inestables = mediana(lineasVentana.map((lv) => lv.filter((x) => x.prominenciaDb >= 12
    && !lineas.some((l) => Math.abs(l.frecuenciaHz - x.frecuenciaHz) <= Math.max(3 * (fs / 4096), x.frecuenciaHz * 0.03))).length));

  const medios = pasoBajo(pasoAlto(util, fs, 150), fs, Math.min(4000, nyquist * 0.9));
  const energias = energiaPorBloques(medios, fs, 20);
  const nivelesDb = Array.from(energias, aDbPotencia);
  const medDb = mediana(nivelesDb);
  const pausasPct = nivelesDb.length ? (100 * nivelesDb.filter((v) => v < medDb - 12).length) / nivelesDb.length : 0;
  const p95 = percentil(nivelesDb, 95);
  const silencioPct = nivelesDb.length ? (100 * nivelesDb.filter((v) => v < p95 - 20).length) / nivelesDb.length : 0;
  const rangoDb = p95 - percentil(nivelesDb, 5);
  const ordenE = Array.from(energias).sort((a, b) => b - a);
  const top = Math.max(1, Math.round(ordenE.length * 0.1));
  const sumaE = ordenE.reduce((s, v) => s + v, 0) || 1;
  const concentracionPct = (100 * ordenE.slice(0, top).reduce((s, v) => s + v, 0)) / sumaE;

  const razones = [];
  let tipo = null;
  if (tonoPct >= 55 && planitudEsp < 0.05 && familia.armonicos < 2) {
    tipo = 'tono';
    razones.push(`El ${redondear(tonoPct, 0)}% de la energía está en una sola frecuencia (${redondear(lineaMax.frecuenciaHz, 0)} Hz).`);
  } else if (concentracionPct >= 65 && silencioPct >= 40) {
    tipo = 'golpes';
    razones.push('La energía está en golpes aislados con silencio entre ellos.');
  } else if ((pausasPct >= 12 || silencioPct >= 15) && rangoDb >= 20) {
    tipo = 'voz';
    razones.push(`Hay pausas y cambios bruscos de volumen (${redondear(pausasPct, 0)}% de pausas), típicos de la voz.`);
  } else if ((lineasPorVentana >= 8 && (desviacionPerfilDb >= 1 || rangoDb >= 8))
    || (similitudLineas < 0.5 && lineasPorVentana >= 4 && desviacionPerfilDb >= 1.5)) {
    tipo = 'musica';
    razones.push('Hay tonos que cambian todo el tiempo, típicos de música o melodías.');
  } else if (planitudEsp >= 0.35 && centroideHz >= 3500 && familia.armonicos < 3) {
    tipo = 'ruido_blanco';
    razones.push('Es un siseo plano y agudo (estática, agua o aire), sin el patrón de giro de un ventilador.');
  } else if (familia.armonicos < 3 && ((vientoPct >= 85 && nivelUtilDb <= -10)
    || (vientoPct >= 70 && centroideHz < 120))) {
    tipo = 'viento';
    razones.push('Casi todo el sonido es aire golpeando el micrófono; no se distingue el ventilador.');
  }

  let p = 50;
  if (familia.armonicos >= 3 && estabilidadLineas >= 0.55) p += 28;
  else if (familia.armonicos >= 2 || (principales.length > 0 && estabilidadLineas >= 0.6)) p += 12;
  if (desviacionPerfilDb <= 1.5) p += 14;
  else if (desviacionPerfilDb <= 2.5) p += 6;
  else if (desviacionPerfilDb > 4) p -= 12;
  if (pausasPct <= 2) p += 6;
  else if (pausasPct >= 10) p -= 15;
  if (rangoDb <= 8) p += 6;
  else if (rangoDb >= 18) p -= 8;
  if (centroideHz >= 100 && centroideHz <= 2500) p += 6;
  else if (centroideHz > 4000) p -= 12;
  if (lineasPorVentana >= 8) p -= 20;
  if (similitudLineas < 0.5 && lineasPorVentana >= 3) p -= 15;
  else if (similitudLineas >= 0.7 && lineasPorVentana >= 1) p += 6;
  if (tipo) p -= 40;
  const puntuacion = clamp(Math.round(p), 0, 100);

  return {
    puntuacion,
    tipoNoVentilador: tipo,
    razones,
    vientoPct: redondear(vientoPct, 1),
    nivelUtilDb: redondear(nivelUtilDb, 1),
    frecuenciaAspasHz: familia.armonicos >= 3 ? redondear(familia.f0Hz, 1) : null,
    armonicosAspas: familia.armonicos,
    lineasTonales: lineas.slice(0, 6).map((l) => ({
      frecuenciaHz: redondear(l.frecuenciaHz, 1), prominenciaDb: redondear(l.prominenciaDb, 1),
    })),
    estabilidadLineas: redondear(estabilidadLineas, 2),
    lineasInestables: inestables,
    similitudLineas: redondear(similitudLineas, 2),
    lineasPorVentana,
    silencioPct: redondear(silencioPct, 1),
    desviacionPerfilDb: redondear(desviacionPerfilDb, 2),
    pausasPct: redondear(pausasPct, 1),
    rangoDinamicoDb: redondear(rangoDb, 1),
    concentracionPct: redondear(concentracionPct, 1),
    tonoPct: redondear(tonoPct, 1),
    centroideUtilHz: redondear(centroideHz, 0),
    planitud: redondear(planitudEsp, 3),
    ventanas: lista.length,
    ventanasContaminadas: contaminadas.filter(Boolean).length,
    _contaminadas: lista.filter((_, i) => contaminadas[i]).map(([a, b]) => [a / fs, b / fs]),
  };
}

module.exports = { analizarHuella, lineasTonales, ventanas };
