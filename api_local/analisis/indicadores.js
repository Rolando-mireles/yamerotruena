const { redondear } = require('../utilidades/matematicas');

function calcularIndicadores(senal) {
  const n = senal.length;
  let suma = 0;
  let sumaCuadrados = 0;
  let pico = 0;

  for (let i = 0; i < n; i++) {
    const v = senal[i];
    suma += v;
    sumaCuadrados += v * v;
    const absoluto = Math.abs(v);
    if (absoluto > pico) pico = absoluto;
  }

  const media = suma / n;
  const rmsGlobal = Math.sqrt(sumaCuadrados / n);

  let sumaVarianza = 0;
  let sumaCuarta = 0;
  for (let i = 0; i < n; i++) {
    const d = senal[i] - media;
    const d2 = d * d;
    sumaVarianza += d2;
    sumaCuarta += d2 * d2;
  }
  const varianza = sumaVarianza / n;
  const curtosis = varianza > 0 ? sumaCuarta / n / (varianza * varianza) : 0;

  return {
    rmsGlobal: redondear(rmsGlobal, 4),
    pico: redondear(pico, 4),
    factorCresta: redondear(rmsGlobal > 0 ? pico / rmsGlobal : 0, 2),
    curtosis: redondear(curtosis, 2),
  };
}

module.exports = { calcularIndicadores };