function aMono(datosCanales) {
  if (datosCanales.length === 1) return datosCanales[0];

  const totalMuestras = datosCanales[0].length;
  const totalCanales = datosCanales.length;
  const mono = new Float32Array(totalMuestras);

  for (let i = 0; i < totalMuestras; i++) {
    let suma = 0;
    for (let c = 0; c < totalCanales; c++) suma += datosCanales[c][i];
    mono[i] = suma / totalCanales;
  }

  return mono;
}

module.exports = { aMono };