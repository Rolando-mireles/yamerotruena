const { pasoAlto, pasoBajo, pasaBanda } = require('../analisis/filtros');

const FS = 44100;

function rngSemilla(semilla) {
  let a = (semilla * 2654435761) >>> 0;
  return () => {
    a = (a + 0x6D2B79F5) >>> 0;
    let t = a;
    t = Math.imul(t ^ (t >>> 15), t | 1);
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}

function crearAzar(semilla) {
  const u = rngSemilla(semilla);
  const azar = {
    u,
    entre: (a, b) => a + (b - a) * u(),
    entero: (a, b) => Math.floor(a + (b - a + 1) * u()),
    gauss: () => {
      const r = Math.sqrt(-2 * Math.log(u() + 1e-12));
      return r * Math.cos(2 * Math.PI * u());
    },
  };
  return azar;
}

function ruidoBlanco(n, az) {
  const s = new Float32Array(n);
  for (let i = 0; i < n; i++) s[i] = az.gauss();
  return s;
}

function ruidoRosa(n, az) {
  const s = new Float32Array(n);
  let b0 = 0; let b1 = 0; let b2 = 0; let b3 = 0; let b4 = 0; let b5 = 0; let b6 = 0;
  for (let i = 0; i < n; i++) {
    const w = az.gauss();
    b0 = 0.99886 * b0 + w * 0.0555179; b1 = 0.99332 * b1 + w * 0.0750759;
    b2 = 0.969 * b2 + w * 0.153852; b3 = 0.8665 * b3 + w * 0.3104856;
    b4 = 0.55 * b4 + w * 0.5329522; b5 = -0.7616 * b5 - w * 0.016898;
    s[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + w * 0.5362) * 0.2;
    b6 = w * 0.115926;
  }
  return s;
}

function rmsDe(s) { let t = 0; for (const v of s) t += v * v; return Math.sqrt(t / s.length); }
function escalar(s, rmsObjetivo) { const r = rmsDe(s) || 1; for (let i = 0; i < s.length; i++) s[i] *= rmsObjetivo / r; return s; }
function sumar(a, b, g = 1) { for (let i = 0; i < a.length; i++) a[i] += g * b[i]; return a; }

function impactos(n, instantes, az, { frecuencia, decaimiento, amplitud, variar = 0.3 }) {
  const s = new Float32Array(n);
  const largo = Math.round(FS * 6 / decaimiento);
  for (const t0 of instantes) {
    const i0 = Math.round(t0 * FS);
    const a = amplitud * (1 - variar + 2 * variar * az.u());
    const f = frecuencia * (1 + 0.02 * az.gauss());
    for (let j = 0; j < largo && i0 + j < n; j++) {
      const t = j / FS;
      s[i0 + j] += a * Math.exp(-t * decaimiento) * Math.sin(2 * Math.PI * f * t);
    }
  }
  return s;
}

function ventiladorBase(n, az, opciones = {}) {
  const rpm = opciones.rpm ?? az.entre(850, 1450);
  const aspas = opciones.aspas ?? az.entero(3, 5);
  const frot = rpm / 60;
  const fbpf = frot * aspas;
  let aire = ruidoRosa(n, az);
  aire = pasoBajo(aire, FS, az.entre(1500, 3500));
  aire = pasoAlto(aire, FS, 35);
  escalar(aire, 1);
  const tonos = new Float32Array(n);
  const nivelTono = az.entre(0.25, 1.1);
  const fases = Array.from({ length: 7 }, () => az.u() * 2 * Math.PI);
  let deriva = 0; let fase = 0;
  for (let i = 0; i < n; i++) {
    if (i % 441 === 0) deriva = 0.98 * deriva + 0.0006 * az.gauss();
    fase += (2 * Math.PI * fbpf * (1 + deriva)) / FS;
    let v = 0;
    for (let h = 1; h <= 6; h++) v += (nivelTono * Math.pow(0.55, h - 1)) * Math.sin(h * fase + fases[h]);
    tonos[i] = v;
  }
  if (az.u() < 0.6) {
    const zum = az.entre(0.05, 0.35);
    for (let i = 0; i < n; i++) {
      const t = i / FS;
      tonos[i] += zum * (Math.sin(2 * Math.PI * 120 * t) + 0.4 * Math.sin(2 * Math.PI * 240 * t));
    }
  }
  sumar(aire, tonos, 1);
  const m = opciones.modulacion ?? az.entre(0.005, 0.03);
  const faseGiro = az.u() * 6.28;
  for (let i = 0; i < n; i++) aire[i] *= 1 + m * Math.sin(2 * Math.PI * frot * (i / FS) + faseGiro);
  return { senal: aire, frot, fbpf, rpm, aspas };
}

function viento(n, az, intensidad) {
  let v = pasoBajo(ruidoBlanco(n, az), FS, az.entre(25, 60));
  escalar(v, 1);
  let rafaga = pasoBajo(ruidoBlanco(n, az), FS, 2);
  escalar(rafaga, 1);
  for (let i = 0; i < n; i++) v[i] *= Math.max(0.2, 1 + 0.6 * rafaga[i]);
  return escalar(v, intensidad);
}

function voz(n, az) {
  const s = new Float32Array(n);
  let t = 0;
  let fase = 0;
  const f0base = az.entre(100, 220);
  while (t < n / FS) {
    const dur = az.entre(0.12, 0.35);
    const pausa = az.u() < 0.35 ? az.entre(0.1, 0.45) : az.entre(0.0, 0.06);
    const F1 = az.entre(350, 800); const F2 = az.entre(900, 2200); const F3 = az.entre(2300, 3000);
    const fricativa = az.u() < 0.3;
    const i0 = Math.round(t * FS); const i1 = Math.min(n, Math.round((t + dur) * FS));
    const seg = new Float32Array(i1 - i0);
    for (let i = 0; i < seg.length; i++) {
      const tt = i / FS;
      const f0 = f0base * (1 + 0.08 * Math.sin(2 * Math.PI * 1.5 * (t + tt)) + 0.01 * az.gauss());
      fase += f0 / FS;
      if (fase >= 1) { fase -= 1; seg[i] = 1; }
    }
    let son = new Float32Array(seg.length);
    if (fricativa) son = pasaBanda(ruidoBlanco(seg.length, az), FS, 3500, 8000);
    else for (const F of [F1, F2, F3]) sumar(son, pasaBanda(seg, FS, F * 0.85, F * 1.15), F === F1 ? 3 : 1.5);
    const env = (i) => Math.sin(Math.PI * Math.min(1, i / seg.length));
    for (let i = 0; i < son.length; i++) s[i0 + i] += son[i] * env(i);
    t += dur + pausa;
  }
  return s;
}

function musica(n, az) {
  const s = new Float32Array(n);
  const tempo = az.entre(90, 140);
  const paso = 60 / tempo / 2;
  const escala = [0, 2, 4, 5, 7, 9, 11, 12];
  const base = az.entre(196, 330);
  for (let t = 0; t < n / FS; t += paso) {
    const notas = az.u() < 0.4 ? 3 : 1;
    for (let k = 0; k < notas; k++) {
      const f = base * Math.pow(2, escala[az.entero(0, 7)] / 12) * (k ? 1.5 : 1);
      const i0 = Math.round(t * FS);
      const largo = Math.round(paso * 1.6 * FS);
      for (let j = 0; j < largo && i0 + j < n; j++) {
        const tt = j / FS;
        let v = 0;
        for (let h = 1; h <= 5; h++) v += Math.sin(2 * Math.PI * h * f * tt) / (h * h);
        s[i0 + j] += 0.5 * v * Math.exp(-tt * 3);
      }
    }
    if (Math.round(t / paso) % 2 === 0) {
      const i0 = Math.round(t * FS);
      for (let j = 0; j < 4000 && i0 + j < n; j++) {
        const tt = j / FS;
        s[i0 + j] += 1.2 * Math.exp(-tt * 25) * Math.sin(2 * Math.PI * 60 * tt * (1 + 2 * Math.exp(-tt * 40)));
      }
    }
  }
  return s;
}

const CASOS = {
  sano: 'sano',
  sano_viento: 'sano',
  sano_lejos: 'sano',
  sano_con_voces: 'sano',
  rodamiento_leve: 'rodamiento',
  rodamiento: 'rodamiento',
  desbalanceo_leve: 'desbalanceo',
  desbalanceo: 'desbalanceo',
  holgura: 'holgura',
  desgaste: 'desgaste',
  voz: 'no_ventilador',
  musica: 'no_ventilador',
  ruido_blanco: 'no_ventilador',
  tono: 'no_ventilador',
  golpes: 'no_ventilador',
  silencio: 'no_ventilador',
  solo_viento: 'no_ventilador',
  cuarto: 'no_ventilador',
  cuarto_calle: 'no_ventilador',
  cuarto_refri: 'no_ventilador',
};

function generar(caso, semilla = 1) {
  const az = crearAzar(semilla * 1000 + Object.keys(CASOS).indexOf(caso));
  const dur = az.entre(4, 8);
  const n = Math.round(dur * FS);
  let s;
  let info = {};

  const conVentilador = !['voz', 'musica', 'ruido_blanco', 'tono', 'golpes', 'silencio', 'solo_viento'].includes(caso)
    && !caso.startsWith('cuarto');
  if (conVentilador) {
    const opciones = {};
    if (caso === 'desbalanceo_leve') opciones.modulacion = az.entre(0.1, 0.16);
    if (caso === 'desbalanceo') opciones.modulacion = az.entre(0.2, 0.4);
    const base = ventiladorBase(n, az, opciones);
    s = base.senal;
    info = { rpm: Math.round(base.rpm), aspas: base.aspas, fbpf: Math.round(base.fbpf) };
    const r = rmsDe(s);

    if (caso.startsWith('rodamiento')) {
      const fdef = base.frot * az.entre(3.1, 3.6);
      const instantes = [];
      for (let t = az.u() / fdef; t < dur; t += (1 / fdef) * (1 + 0.01 * az.gauss())) instantes.push(t);
      const amp = r * (caso === 'rodamiento_leve' ? az.entre(0.5, 0.9) : az.entre(1.5, 3));
      sumar(s, impactos(n, instantes, az, {
        frecuencia: az.entre(2500, 6000), decaimiento: az.entre(700, 1300), amplitud: amp,
      }));
      info.fdefecto = Math.round(fdef);
    }
    if (caso === 'holgura') {
      const instantes = [];
      const tasa = az.entre(3, 9);
      for (let t = 0; t < dur; t += -Math.log(az.u() + 1e-9) / tasa) instantes.push(t);
      for (let t = az.u(); t < dur; t += 1 / base.frot) if (az.u() < 0.35) instantes.push(t);
      sumar(s, impactos(n, instantes, az, {
        frecuencia: az.entre(800, 3000), decaimiento: az.entre(250, 600), amplitud: r * az.entre(2, 5), variar: 0.6,
      }));
    }
    if (caso === 'desgaste') {
      const fch = az.entre(2000, 5000);
      const ch = new Float32Array(n);
      let fase = 0;
      for (let i = 0; i < n; i++) {
        const t = i / FS;
        const f = fch * (1 + 0.012 * Math.sin(2 * Math.PI * 0.7 * t));
        fase += (2 * Math.PI * f) / FS;
        ch[i] = Math.sin(fase) * (1 + 0.3 * Math.sin(2 * Math.PI * base.frot * t));
      }
      sumar(s, ch, r * az.entre(0.25, 0.6));
      sumar(s, escalar(pasaBanda(ruidoBlanco(n, az), FS, 3000, 9000), 1), r * az.entre(0.2, 0.4));
    }
    if (caso === 'sano_viento' || az.u() < 0.15) sumar(s, viento(n, az, r * (caso === 'sano_viento' ? az.entre(3, 8) : az.entre(0.3, 1))));
    if (caso === 'sano_con_voces') {
      const v = voz(n, az);
      const desde = Math.round(n * az.entre(0.1, 0.5));
      const hasta = Math.min(n, desde + Math.round(FS * az.entre(1, 1.8)));
      const tramo = new Float32Array(n);
      for (let i = desde; i < hasta; i++) tramo[i] = v[i];
      sumar(s, escalar(tramo, 1), r * az.entre(0.15, 0.3));
    }
    const nivel = caso === 'sano_lejos' ? az.entre(0.004, 0.012) : az.entre(0.03, 0.2);
    escalar(s, nivel);
  } else if (caso === 'voz') {
    s = escalar(voz(n, az), az.entre(0.03, 0.15));
  } else if (caso === 'musica') {
    s = escalar(musica(n, az), az.entre(0.05, 0.2));
  } else if (caso === 'ruido_blanco') {
    s = escalar(ruidoBlanco(n, az), az.entre(0.03, 0.15));
  } else if (caso === 'tono') {
    const f = [440, 1000, 2000, 3000][az.entero(0, 3)];
    s = new Float32Array(n);
    for (let i = 0; i < n; i++) s[i] = 0.3 * Math.sin((2 * Math.PI * f * i) / FS);
  } else if (caso === 'golpes') {
    const instantes = [];
    for (let t = az.entre(0.1, 0.4); t < dur; t += az.entre(0.3, 1.0)) instantes.push(t);
    s = impactos(n, instantes, az, { frecuencia: az.entre(500, 2500), decaimiento: az.entre(60, 200), amplitud: 0.6 });
  } else if (caso === 'silencio') {
    s = escalar(ruidoRosa(n, az), az.entre(0.0005, 0.003));
  } else if (caso === 'solo_viento') {
    s = viento(n, az, az.entre(0.05, 0.2));
  } else if (caso.startsWith('cuarto')) {
    s = escalar(pasoAlto(ruidoRosa(n, az), FS, 30), 1);
    if (caso === 'cuarto_calle') {
      s = sumar(escalar(s, 0.5), escalar(pasoBajo(ruidoBlanco(n, az), FS, 250), 1));
    }
    if (caso === 'cuarto_refri') {
      const base = az.u() < 0.5 ? 60 : 120;
      const z = new Float32Array(n);
      for (let i = 0; i < n; i++) {
        const w = (2 * Math.PI * base * i) / FS;
        z[i] = Math.sin(w) + 0.5 * Math.sin(2 * w) + 0.3 * Math.sin(3 * w) + 0.2 * Math.sin(4 * w);
      }
      sumar(s, escalar(z, 1), az.entre(0.4, 1));
    }
    escalar(s, 10 ** (az.entre(-48, -34) / 20));
  }

  sumar(s, ruidoBlanco(n, az), az.entre(0.0002, 0.0008));
  s = pasoAlto(s, FS, 30);
  for (let i = 0; i < n; i++) s[i] = Math.max(-1, Math.min(1, s[i]));
  return { muestras: s, fs: FS, esperado: CASOS[caso], info };
}

function aWav(muestras, fs = FS) {
  const datos = Buffer.alloc(muestras.length * 2);
  for (let i = 0; i < muestras.length; i++) {
    datos.writeInt16LE(Math.round(Math.max(-1, Math.min(1, muestras[i])) * 32767), i * 2);
  }
  const c = Buffer.alloc(44);
  c.write('RIFF', 0); c.writeUInt32LE(36 + datos.length, 4); c.write('WAVE', 8);
  c.write('fmt ', 12); c.writeUInt32LE(16, 16); c.writeUInt16LE(1, 20); c.writeUInt16LE(1, 22);
  c.writeUInt32LE(fs, 24); c.writeUInt32LE(fs * 2, 28); c.writeUInt16LE(2, 32); c.writeUInt16LE(16, 34);
  c.write('data', 36); c.writeUInt32LE(datos.length, 40);
  return Buffer.concat([c, datos]);
}

module.exports = { generar, aWav, CASOS, FS };
