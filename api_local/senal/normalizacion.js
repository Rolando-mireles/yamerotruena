function quitarOffsetDC(senal, offset) {
  const salida = new Float32Array(senal.length);
  for (let i = 0; i < senal.length; i++) salida[i] = senal[i] - offset;
  return salida;
}

function buscarPico(senal) {
  let pico = 0;
  for (let i = 0; i < senal.length; i++) {
    const absoluto = Math.abs(senal[i]);
    if (absoluto > pico) pico = absoluto;
  }
  return pico;
}

function normalizarPico(senal, objetivo = 1.0) {
  const pico = buscarPico(senal);
  if (pico < 1e-9) return { senal, ganancia: 1 };

  const ganancia = objetivo / pico;
  const salida = new Float32Array(senal.length);
  for (let i = 0; i < senal.length; i++) salida[i] = senal[i] * ganancia;

  return { senal: salida, ganancia };
}

module.exports = { quitarOffsetDC, normalizarPico };