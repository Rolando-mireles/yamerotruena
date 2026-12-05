const { analisis: CFG } = require('../config');
const { redondear } = require('../utilidades/matematicas');

function calcularRmsPorVentanas(senal, frecuenciaMuestreo, ventanaMs) {
  const tamano = Math.max(1, Math.round((frecuenciaMuestreo * ventanaMs) / 1000));
  const valores = [];

  for (let inicio = 0; inicio + tamano <= senal.length; inicio += tamano) {
    let suma = 0;
    for (let i = inicio; i < inicio + tamano; i++) suma += senal[i] * senal[i];
    valores.push(Math.sqrt(suma / tamano));
  }

  return valores;
}

function estadisticasDeLista(valores) {
  const n = valores.length;
  let suma = 0;
  let maximo = -Infinity;
  let minimo = Infinity;

  for (const v of valores) {
    suma += v;
    if (v > maximo) maximo = v;
    if (v < minimo) minimo = v;
  }

  const promedio = suma / n;
  let sumaDesviaciones = 0;
  for (const v of valores) sumaDesviaciones += (v - promedio) ** 2;
  const desviacion = Math.sqrt(sumaDesviaciones / n);

  return { promedio, maximo, minimo, desviacion };
}

function reducirSerie(valores, puntosMaximos) {
  if (valores.length <= puntosMaximos) return valores;

  const grupo = Math.ceil(valores.length / puntosMaximos);
  const reducida = [];
  for (let i = 0; i < valores.length; i += grupo) {
    const trozo = valores.slice(i, i + grupo);
    reducida.push(trozo.reduce((a, b) => a + b, 0) / trozo.length);
  }
  return reducida;
}

function analizarRms(senal, frecuenciaMuestreo) {
  const valores = calcularRmsPorVentanas(
    senal, frecuenciaMuestreo, CFG.VENTANA_RMS_MS
  );
  const { promedio, maximo, minimo, desviacion } = estadisticasDeLista(valores);

  return {
    ventanaMs: CFG.VENTANA_RMS_MS,
    totalVentanas: valores.length,
    promedio: redondear(promedio, 4),
    maximo: redondear(maximo, 4),
    minimo: redondear(minimo, 4),
    desviacion: redondear(desviacion, 4),
    coeficienteVariacion: redondear(promedio > 0 ? desviacion / promedio : 0, 3),
    serie: reducirSerie(valores, CFG.PUNTOS_MAXIMOS_SERIE_RMS).map((v) =>
      redondear(v, 4)
    ),
  };
}

module.exports = { analizarRms };