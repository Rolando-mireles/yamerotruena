function esPotenciaDeDos(n) {
  return n > 0 && (n & (n - 1)) === 0;
}

function invertirBits(re, im) {
  const n = re.length;
  for (let i = 1, j = 0; i < n; i++) {
    let bit = n >> 1;
    for (; j & bit; bit >>= 1) j ^= bit;
    j ^= bit;

    if (i < j) {
      const tr = re[i]; re[i] = re[j]; re[j] = tr;
      const ti = im[i]; im[i] = im[j]; im[j] = ti;
    }
  }
}

function fft(re, im) {
  const n = re.length;
  if (!esPotenciaDeDos(n) || im.length !== n) {
    throw new Error('La FFT necesita arreglos del mismo tamaño y potencia de 2');
  }

  invertirBits(re, im);

  for (let largo = 2; largo <= n; largo <<= 1) {
    const mitad = largo >> 1;
    const angulo = (-2 * Math.PI) / largo;
    const pasoRe = Math.cos(angulo);
    const pasoIm = Math.sin(angulo);

    for (let inicio = 0; inicio < n; inicio += largo) {
      let giroRe = 1;
      let giroIm = 0;

      for (let k = 0; k < mitad; k++) {
        const a = inicio + k;
        const b = a + mitad;

        const productoRe = re[b] * giroRe - im[b] * giroIm;
        const productoIm = re[b] * giroIm + im[b] * giroRe;

        re[b] = re[a] - productoRe;       
        im[b] = im[a] - productoIm;
        re[a] = re[a] + productoRe;
        im[a] = im[a] + productoIm;

        const siguienteRe = giroRe * pasoRe - giroIm * pasoIm;
        giroIm = giroRe * pasoIm + giroIm * pasoRe;
        giroRe = siguienteRe;
      }
    }
  }
}

function ifft(re, im) {
  const n = re.length;
  for (let i = 0; i < n; i++) im[i] = -im[i];
  fft(re, im);
  for (let i = 0; i < n; i++) {
    re[i] = re[i] / n;
    im[i] = -im[i] / n;
  }
}

module.exports = { fft, ifft, esPotenciaDeDos };