module.exports = {

  PUERTO: Number(process.env.PUERTO) || 3000,
  TAMANO_MAXIMO_MB: 15,

  validacion: {
    DURACION_MINIMA_S: 1,
    DURACION_RECOMENDADA_S: 3,
    FS_MINIMA_HZ: 8000,
    PICO_MINIMO: 0.001,
    NIVEL_BAJO_DBFS: -45,
    CLIPPING_MAXIMO_PCT: 1,
    OFFSET_DC_MAXIMO: 0.05,
  },

  analisis: {
    VENTANA_RMS_MS: 50,
    PUNTOS_MAXIMOS_SERIE_RMS: 300,
    TAMANO_FFT: 4096,
    SOLAPE_FFT: 0.5,
    PICOS_A_DEVOLVER: 5,
    PICOS_RANGO_DB: 40,
    SEPARACION_MINIMA_HZ: 30,
    FRECUENCIA_MINIMA_HZ: 20,
    BANDAS: [
      { nombre: 'graves', desde: 20, hasta: 200 },
      { nombre: 'medios', desde: 200, hasta: 2000 },
      { nombre: 'agudos', desde: 2000, hasta: 8000 },
      { nombre: 'muy agudos', desde: 8000, hasta: 24000 },
    ],
  },

  envolvente: {
    BANDAS_HZ: [[1000, 3000], [2000, 5000], [3000, 8000], [5000, 10000]],
    ANCHO_MINIMO_BANDA_HZ: 500,
    MARGEN_NYQUIST: 0.95,
    ENERGIA_MINIMA_RELATIVA: 0.001,
    MODULACION_MINIMA: 0.001,
    PROMINENCIA_MINIMA_DB: 10,
    MAX_SEGUNDOS: 10,
    FS_ENVOLVENTE_HZ: 2000,
    TAMANO_FFT: 2048,
    FRECUENCIA_MINIMA_HZ: 5,
    FRECUENCIA_MAXIMA_HZ: 500,
    PICOS_A_DEVOLVER: 5,
    SEPARACION_MINIMA_HZ: 3,
    PICOS_RANGO_DB: 30,
    ARMONICOS_A_BUSCAR: 4,
  },
};