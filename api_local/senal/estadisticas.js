const SATURACION = 0.99;

function estadisticas(senal) {
  const total = senal.length;
  let suma = 0;
  let sumaCuadrados = 0;
  let pico = 0;
  let saturadas = 0;
  let invalidas = 0;

  for (let i = 0; i < total; i++) {
    const valor = senal[i];

    if (!Number.isFinite(valor)) {
      invalidas++;
      continue;
    }

    suma += valor;
    sumaCuadrados += valor * valor;

    const absoluto = Math.abs(valor);
    if (absoluto > pico) pico = absoluto;
    if (absoluto >= SATURACION) saturadas++;
  }

  const validas = total - invalidas || 1;

  return {
    pico,
    rms: Math.sqrt(sumaCuadrados / validas),
    offsetDC: suma / validas,
    saturadasPct: (saturadas / (total || 1)) * 100,
    invalidas,
  };
}

module.exports = { estadisticas };