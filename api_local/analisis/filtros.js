const Q_BUTTER4 = [0.5412, 1.3066];

function coeficientes(tipo, frecuencia, fs, q) {
  const w0 = (2 * Math.PI * Math.min(frecuencia, fs * 0.49)) / fs;
  const cos = Math.cos(w0);
  const alfa = Math.sin(w0) / (2 * q);
  let b0; let b1; let b2;
  if (tipo === 'alto') {
    b0 = (1 + cos) / 2; b1 = -(1 + cos); b2 = (1 + cos) / 2;
  } else if (tipo === 'bajo') {
    b0 = (1 - cos) / 2; b1 = 1 - cos; b2 = (1 - cos) / 2;
  } else {
    b0 = alfa; b1 = 0; b2 = -alfa;
  }
  const a0 = 1 + alfa;
  return {
    b0: b0 / a0, b1: b1 / a0, b2: b2 / a0, a1: (-2 * cos) / a0, a2: (1 - alfa) / a0,
  };
}

function aplicarBiquad(entrada, c) {
  const salida = new Float32Array(entrada.length);
  let x1 = 0; let x2 = 0; let y1 = 0; let y2 = 0;
  for (let i = 0; i < entrada.length; i++) {
    const x = entrada[i];
    const y = c.b0 * x + c.b1 * x1 + c.b2 * x2 - c.a1 * y1 - c.a2 * y2;
    salida[i] = y;
    x2 = x1; x1 = x; y2 = y1; y1 = y;
  }
  return salida;
}

function butter4(senal, fs, tipo, frecuencia) {
  let s = senal;
  for (const q of Q_BUTTER4) s = aplicarBiquad(s, coeficientes(tipo, frecuencia, fs, q));
  return s;
}

const pasoAlto = (senal, fs, f) => butter4(senal, fs, 'alto', f);
const pasoBajo = (senal, fs, f) => butter4(senal, fs, 'bajo', f);

function pasaBanda(senal, fs, desde, hasta) {
  let s = senal;
  if (desde > 0) s = pasoAlto(s, fs, desde);
  if (hasta < fs / 2) s = pasoBajo(s, fs, hasta);
  return s;
}

function envolvente(senal, fs, fsObjetivo) {
  const factor = Math.max(1, Math.floor(fs / fsObjetivo));
  const n = Math.floor(senal.length / factor);
  const salida = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    let s = 0;
    const base = i * factor;
    for (let j = 0; j < factor; j++) s += Math.abs(senal[base + j]);
    salida[i] = s / factor;
  }
  return { senal: salida, fs: fs / factor };
}

function energiaPorBloques(senal, fs, ms) {
  const tam = Math.max(1, Math.round((fs * ms) / 1000));
  const n = Math.floor(senal.length / tam);
  const salida = new Float64Array(n);
  for (let b = 0; b < n; b++) {
    let s = 0;
    const base = b * tam;
    for (let j = 0; j < tam; j++) s += senal[base + j] * senal[base + j];
    salida[b] = s / tam;
  }
  return salida;
}

function rms(senal) {
  let s = 0;
  for (let i = 0; i < senal.length; i++) s += senal[i] * senal[i];
  return senal.length > 0 ? Math.sqrt(s / senal.length) : 0;
}

function percentil(valores, p) {
  if (!valores.length) return 0;
  const orden = Array.from(valores).sort((a, b) => a - b);
  const pos = Math.min(orden.length - 1, Math.max(0, Math.round((p / 100) * (orden.length - 1))));
  return orden[pos];
}

const mediana = (valores) => percentil(valores, 50);
const aDbPotencia = (p) => 10 * Math.log10(p + 1e-20);

module.exports = {
  pasoAlto, pasoBajo, pasaBanda, envolvente, energiaPorBloques, rms, percentil, mediana, aDbPotencia,
};
