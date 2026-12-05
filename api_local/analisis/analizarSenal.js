const { calcularIndicadores } = require('./indicadores');
const { analizarRms } = require('./rmsVentanas');
const { analizarEspectro } = require('./espectro');
const { analizarEnvolvente } = require('./envolvente');
const { analizarHuella } = require('./huella');
const { analizarFallas } = require('./fallas');
const { pasoAlto } = require('./filtros');
const { construirGraficas } = require('./graficas');

const CORTE_VIENTO_HZ = 60;

function analizarSenal(senalNormalizada, frecuenciaMuestreo) {
  const util = pasoAlto(senalNormalizada, frecuenciaMuestreo, CORTE_VIENTO_HZ);
  const huella = analizarHuella(senalNormalizada, util, frecuenciaMuestreo);
  const fallas = analizarFallas(util, frecuenciaMuestreo, huella);
  return {
    indicadores: calcularIndicadores(util),
    rms: analizarRms(util, frecuenciaMuestreo),
    espectro: analizarEspectro(senalNormalizada, frecuenciaMuestreo),
    envolvente: analizarEnvolvente(util, frecuenciaMuestreo),
    huella,
    fallas,
    graficas: construirGraficas(senalNormalizada, util, frecuenciaMuestreo),
  };
}

module.exports = { analizarSenal };
