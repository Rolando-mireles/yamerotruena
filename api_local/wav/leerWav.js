const FORMATO_PCM = 1;
const FORMATO_FLOAT = 3;
const FORMATO_EXTENSIBLE = 0xfffe;

function verificarCabecera(buffer) {
  if (buffer.length < 44) {
    throw new Error('el archivo es demasiado pequeño para ser un WAV');
  }
  const esRiff = buffer.toString('ascii', 0, 4) === 'RIFF';
  const esWave = buffer.toString('ascii', 8, 12) === 'WAVE';
  if (!esRiff || !esWave) {
    throw new Error('El archivo no es un WAV valido');
  }
}

function leerBloqueFmt(buffer, inicio, tamano) {
  let formato = buffer.readUInt16LE(inicio);

  if (formato === FORMATO_EXTENSIBLE && tamano >= 26) {
    formato = buffer.readUInt16LE(inicio + 24);
  }

  return {
    formato,
    canales: buffer.readUInt16LE(inicio + 2),
    frecuenciaMuestreo: buffer.readUInt32LE(inicio + 4),
    bitsPorMuestra: buffer.readUInt16LE(inicio + 14),
  };
}

function calcularBytesDeDatos(buffer, inicio, tamanoDeclarado) {
  const disponible = buffer.length - inicio;
  const tamanoInvalido =
    tamanoDeclarado === 0 ||
    tamanoDeclarado === 0xffffffff ||
    tamanoDeclarado > disponible;

  return tamanoInvalido ? disponible : tamanoDeclarado;
}

function buscarBloques(buffer) {
  let fmt = null;
  let dataInicio = -1;
  let dataBytes = 0;
  let pos = 12;

  while (pos + 8 <= buffer.length) {
    const id = buffer.toString('ascii', pos, pos + 4);
    const tamano = buffer.readUInt32LE(pos + 4);
    const inicio = pos + 8;

    if (id === 'fmt ') {
      fmt = leerBloqueFmt(buffer, inicio, tamano);
    } else if (id === 'data') {
      dataInicio = inicio;
      dataBytes = calcularBytesDeDatos(buffer, inicio, tamano);
      break;
    }

    pos = inicio + tamano + (tamano % 2);
  }

  if (!fmt) throw new Error("El WAV no tiene el bloque 'fmt '");
  if (dataInicio < 0) throw new Error("El WAV no tiene el bloque 'data'");

  return { fmt, dataInicio, dataBytes };
}

function verificarFormatoSoportado(fmt) {
  const { formato, canales, frecuenciaMuestreo, bitsPorMuestra } = fmt;

  const esPcmEntero =
    formato === FORMATO_PCM && [8, 16, 24, 32].includes(bitsPorMuestra);
  const esPcmFloat =
    formato === FORMATO_FLOAT && [32, 64].includes(bitsPorMuestra);

  if (!esPcmEntero && !esPcmFloat) {
    throw new Error(
      `formato de audio no soportado (codigo ${formato}, ${bitsPorMuestra} bits). ` +
        'se necesita WAV sin compresión.'
    );
  }
  if (canales < 1 || frecuenciaMuestreo < 1) {
    throw new Error('Encabezado WAV invalido (canales o frecuencia en 0)');
  }
}

function leerMuestra(buffer, pos, formato, bits) {
  if (formato === FORMATO_PCM) {
    switch (bits) {
      case 8:  return (buffer.readUInt8(pos) - 128) / 128;
      case 16: return buffer.readInt16LE(pos) / 32768;
      case 24: return buffer.readIntLE(pos, 3) / 8388608;
      case 32: return buffer.readInt32LE(pos) / 2147483648;
    }
  }
  if (formato === FORMATO_FLOAT) {
    if (bits === 32) return buffer.readFloatLE(pos);
    if (bits === 64) return buffer.readDoubleLE(pos);
  }
  return 0;
}

function decodificarCanales(buffer, fmt, dataInicio, dataBytes) {
  const { formato, canales, bitsPorMuestra } = fmt;
  const bytesPorMuestra = bitsPorMuestra / 8;
  const totalFrames = Math.floor(dataBytes / (bytesPorMuestra * canales));

  const datosCanales = Array.from(
    { length: canales },
    () => new Float32Array(totalFrames)
  );

  let pos = dataInicio;
  for (let i = 0; i < totalFrames; i++) {
    for (let c = 0; c < canales; c++) {
      datosCanales[c][i] = leerMuestra(buffer, pos, formato, bitsPorMuestra);
      pos += bytesPorMuestra;
    }
  }

  return { datosCanales, totalFrames };
}

function nombreFormato(formato, bits) {
  return formato === FORMATO_FLOAT ? `PCM float ${bits} bits` : `PCM ${bits} bits`;
}

function leerWav(buffer) {
  verificarCabecera(buffer);

  const { fmt, dataInicio, dataBytes } = buscarBloques(buffer);
  verificarFormatoSoportado(fmt);

  const { datosCanales, totalFrames } = decodificarCanales(
    buffer, fmt, dataInicio, dataBytes
  );

  return {
    formato: fmt.formato,
    canales: fmt.canales,
    frecuenciaMuestreo: fmt.frecuenciaMuestreo,
    bitsPorMuestra: fmt.bitsPorMuestra,
    totalFrames,
    duracionSegundos: totalFrames / fmt.frecuenciaMuestreo,
    datosCanales,
  };
}

module.exports = { leerWav, nombreFormato };