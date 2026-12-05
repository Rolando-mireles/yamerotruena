const fs = require('fs');
const path = require('path');

const FS = 44100;
const DURACION_S = 6;
const CARPETA = path.join(__dirname, 'audios');

function crearAleatorio(semilla) {
  let estado = semilla;
  return () => {
    estado = (estado * 1664525 + 1013904223) % 4294967296;
    return estado / 4294967296 * 2 - 1;
  };
}

function guardarWav(nombre, muestras) {
  const datos = Buffer.alloc(muestras.length * 2);
  for (let i = 0; i < muestras.length; i++) {
    const v = Math.max(-1, Math.min(1, muestras[i]));
    datos.writeInt16LE(Math.round(v * 32767), i * 2);
  }

  const cabecera = Buffer.alloc(44);
  cabecera.write('RIFF', 0);
  cabecera.writeUInt32LE(36 + datos.length, 4);
  cabecera.write('WAVE', 8);
  cabecera.write('fmt ', 12);
  cabecera.writeUInt32LE(16, 16);
  cabecera.writeUInt16LE(1, 20);
  cabecera.writeUInt16LE(1, 22);
  cabecera.writeUInt32LE(FS, 24);
  cabecera.writeUInt32LE(FS * 2, 28);
  cabecera.writeUInt16LE(2, 32);
  cabecera.writeUInt16LE(16, 34);
  cabecera.write('data', 36);
  cabecera.writeUInt32LE(datos.length, 40);

  fs.mkdirSync(CARPETA, { recursive: true });
  const ruta = path.join(CARPETA, nombre);
  fs.writeFileSync(ruta, Buffer.concat([cabecera, datos]));
  console.log('Creado:', ruta);
}

function generarTono(frecuencia, amplitud) {
  const n = FS * DURACION_S;
  const salida = new Float32Array(n);
  for (let i = 0; i < n; i++) {
    salida[i] = amplitud * Math.sin((2 * Math.PI * frecuencia * i) / FS);
  }
  return salida;
}

function generarVentilador({ conFalla, semilla, amplitudGolpe = 0.45 }) {
  const n = FS * DURACION_S;
  const aleatorio = crearAleatorio(semilla);
  const salida = new Float32Array(n);

  const armonicos = [
    { frecuencia: 120, amplitud: 0.35 },
    { frecuencia: 240, amplitud: 0.18 },
    { frecuencia: 360, amplitud: 0.09 },
  ];

  for (let i = 0; i < n; i++) {
    const t = i / FS;
    let v = 0;
    for (const a of armonicos) {
      v += a.amplitud * Math.sin(2 * Math.PI * a.frecuencia * t);
    }
    v += 0.03 * aleatorio();
    salida[i] = v;
  }

  if (conFalla) {
    const frecuenciaGolpes = 85;
    const frecuenciaResonancia = 3200;
    const periodo = Math.round(FS / frecuenciaGolpes);
    const duracionGolpe = Math.round(FS * 0.004);

    for (let inicio = 0; inicio < n; inicio += periodo) {
      for (let j = 0; j < duracionGolpe && inicio + j < n; j++) {
        const t = j / FS;
        const decaimiento = Math.exp(-t * 900);
        salida[inicio + j] +=
          amplitudGolpe * decaimiento * Math.sin(2 * Math.PI * frecuenciaResonancia * t);
      }
    }
  }

  return salida;
}

guardarWav('tono_1000hz.wav', generarTono(1000, 0.5));
guardarWav('ventilador_sano.wav', generarVentilador({ conFalla: false, semilla: 7 }));
guardarWav('ventilador_falla.wav', generarVentilador({ conFalla: true, semilla: 7 }));
guardarWav(
  'ventilador_falla_leve.wav',
  generarVentilador({ conFalla: true, semilla: 7, amplitudGolpe: 0.1 })
);