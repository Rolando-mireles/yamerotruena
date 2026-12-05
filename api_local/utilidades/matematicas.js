function aDb(valor) {
  return valor > 0 ? Math.max(20 * Math.log10(valor), -120) : -120;
}

function redondear(numero, decimales = 2) {
  return Number(numero.toFixed(decimales));
}

module.exports = { aDb, redondear };