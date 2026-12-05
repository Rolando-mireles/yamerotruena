const fs = require('fs');
const path = require('path');
const { generar, aWav, CASOS } = require('./sinteticos');
const { prepararSenal } = require('../senal/prepararSenal');
const { analizarSenal } = require('../analisis/analizarSenal');

const R = Number(process.argv[2]) || 4;
const med = (a) => { const s = [...a].sort((x, y) => x - y); return s[Math.floor(s.length / 2)]; };
const campos = (a) => {
  const h = a.huella; const f = a.fallas;
  return {
    huella: h.puntuacion, tipo: h.tipoNoVentilador || '-', viento: h.vientoPct, util: h.nivelUtilDb, sim: h.similitudLineas, lpv: h.lineasPorVentana, sil: h.silencioPct, aspas: h.armonicosAspas,
    estab: h.estabilidadLineas, inest: h.lineasInestables, desv: h.desviacionPerfilDb, pausas: h.pausasPct,
    rango: h.rangoDinamicoDb, conc: h.concentracionPct, tono: h.tonoPct, cent: h.centroideUtilHz, plan: h.planitud,
    rodProm: f.rodamiento.prominenciaDb, rodArm: f.rodamiento.armonicos, rodCurt: f.rodamiento.curtosisBanda, rodCons: f.rodamiento.consistencia,
    modProf: f.desbalanceo.profundidad, modProm: f.desbalanceo.prominenciaDb, modCons: f.desbalanceo.consistencia,
    golpes: f.holgura.porSegundo, irreg: f.holgura.irregularidad, golCons: f.holgura.consistencia,
    agudos: f.desgaste.relacionAgudosDb, chirr: f.desgaste.chirridoDb, chCons: f.desgaste.consistencia,
  };
};
function fila(nombre, lista) {
  const claves = Object.keys(lista[0]);
  const out = claves.map((k) => {
    const v = lista.map((x) => x[k]);
    if (typeof v[0] === 'string') return `${k}=${[...new Set(v)].join('/')}`;
    return `${k}=${Number(med(v).toFixed(2))}`;
  });
  console.log(nombre.padEnd(17), out.join(' '));
}
for (const caso of Object.keys(CASOS)) {
  const lista = [];
  for (let r = 1; r <= R; r++) {
    const { muestras, fs: f } = generar(caso, r);
    const { resumen, senalNormalizada, frecuenciaMuestreo } = prepararSenal(aWav(muestras, f));
    if (!resumen.valido) continue;
    lista.push(campos(analizarSenal(senalNormalizada, frecuenciaMuestreo)));
  }
  if (lista.length) fila(caso, lista);
}
const dir = path.join(__dirname, '..', 'uploads');
if (fs.existsSync(dir)) {
  for (const f of fs.readdirSync(dir)) {
    const { resumen, senalNormalizada, frecuenciaMuestreo } = prepararSenal(fs.readFileSync(path.join(dir, f)));
    if (!resumen.valido || resumen.duracionSegundos < 1) continue;
    fila('real ' + f.slice(9, 19), [campos(analizarSenal(senalNormalizada, frecuenciaMuestreo))]);
  }
}
