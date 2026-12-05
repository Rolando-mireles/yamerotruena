const { generar, aWav, CASOS } = require('./sinteticos');
const { prepararSenal } = require('../senal/prepararSenal');
const { analizarSenal } = require('../analisis/analizarSenal');
const { diagnosticar } = require('../analisis/diagnostico');

const REPETICIONES = Number(process.argv[2]) || 8;
const SOLO = process.argv[3];

function etiquetar(d) {
  if (d.estado === 'sano') return 'sano';
  if (d.estado === 'indeterminado') return 'indeterminado';
  if (d.estado === 'no_es_ventilador' || d.estado === 'audio_invalido') return 'no_ventilador';
  const f = (d.posiblesFallas?.[0]?.falla || '').toLowerCase();
  if (f.includes('rodamiento')) return 'rodamiento';
  if (f.includes('desbalanceo')) return 'desbalanceo';
  if (f.includes('holgura')) return 'holgura';
  if (f.includes('desgaste')) return 'desgaste';
  return d.estado;
}

function diagnosticarMuestras(muestras, fs) {
  const { resumen, senalNormalizada, frecuenciaMuestreo } = prepararSenal(aWav(muestras, fs));
  const analisis = resumen.valido ? analizarSenal(senalNormalizada, frecuenciaMuestreo) : null;
  return diagnosticar(resumen, analisis, {});
}

let total = 0; let aciertos = 0;
const confCorrecta = []; const confIncorrecta = [];
const inicio = Date.now();
console.log(`caso                 esperado       aciertos  conf.media  resultados`);
for (const caso of Object.keys(CASOS)) {
  if (SOLO && caso !== SOLO) continue;
  const cuenta = {};
  let ok = 0; let sumaConf = 0;
  for (let r = 1; r <= REPETICIONES; r++) {
    const { muestras, fs, esperado } = generar(caso, r);
    const d = diagnosticarMuestras(muestras, fs);
    const pred = etiquetar(d);
    cuenta[pred] = (cuenta[pred] || 0) + 1;
    const bien = pred === esperado;
    if (bien) { ok++; confCorrecta.push(d.confianza); } else confIncorrecta.push(d.confianza);
    sumaConf += d.confianza;
    if (process.env.DETALLE && !bien) {
      console.log(`   ✗ ${caso}#${r} → ${pred} ${d.confianza}% · ${d.titulo} · ${d.detalle}`);
    }
  }
  total += REPETICIONES; aciertos += ok;
  const dist = Object.entries(cuenta).map(([k, v]) => `${k}:${v}`).join(' ');
  console.log(`${caso.padEnd(20)} ${CASOS[caso].padEnd(14)} ${String(ok).padStart(2)}/${REPETICIONES}     ${(sumaConf / REPETICIONES).toFixed(0).padStart(3)}%       ${dist}`);
}
const prom = (a) => (a.length ? (a.reduce((x, y) => x + y, 0) / a.length).toFixed(0) : '-');
console.log(`\nPrecisión total: ${aciertos}/${total} = ${((100 * aciertos) / total).toFixed(1)}%`);
console.log(`Confianza media cuando acierta: ${prom(confCorrecta)}% · cuando falla: ${prom(confIncorrecta)}%`);
console.log(`Tiempo: ${((Date.now() - inicio) / 1000).toFixed(1)} s`);
