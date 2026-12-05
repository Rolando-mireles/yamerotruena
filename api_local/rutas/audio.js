const multer = require('multer');
const { TAMANO_MAXIMO_MB, envolvente: CFG_ENVOLVENTE } = require('../config');
const { prepararSenal } = require('../senal/prepararSenal');
const { analizarSenal } = require('../analisis/analizarSenal');
const { diagnosticar } = require('../analisis/diagnostico');

const upload = multer({
  storage: multer.memoryStorage(),
  limits: { fileSize: TAMANO_MAXIMO_MB * 1024 * 1024, files: 1 },
});

function recibirAudio(req, res, next) {
  upload.single('audio')(req, res, (error) => {
    if (!error) return next();

    if (error.code === 'LIMIT_FILE_SIZE') {
      return res.status(413).json({
        mensaje: `El audio supera el máximo de ${TAMANO_MAXIMO_MB} MB`,
        valido: false,
      });
    }
    return res.status(400).json({
      mensaje: `No se pudo recibir el audio: ${error.message}`,
      valido: false,
    });
  });
}

function imprimirEnConsola(resumen) {
  const f = resumen.formato;

  console.log('Formato :', f.tipo);
  console.log('Canales :', f.canalesOriginales, f.convertidoAMono ? '(→ mono)' : '(mono)');
  console.log('Fs      :', f.frecuenciaMuestreoHz, 'Hz');
  console.log('Duración:', resumen.duracionSegundos, 's');
  console.log('Muestras:', resumen.totalMuestras);
  console.log(
    'Original   → pico', resumen.original.picoDbfs, 'dBFS | RMS',
    resumen.original.rmsDbfs, 'dBFS | DC', resumen.original.offsetDC
  );
  console.log(
    'Normalizada→ pico', resumen.normalizada.picoDbfs, 'dBFS | RMS',
    resumen.normalizada.rmsDbfs, 'dBFS | ganancia x', resumen.normalizada.gananciaAplicada
  );
  console.log('Válido  :', resumen.valido ? 'SÍ' : 'NO');
  resumen.errores.forEach((e) => console.log('  ERROR      :', e));
  resumen.advertencias.forEach((a) => console.log('  ADVERTENCIA:', a));
}

function imprimirAnalisis(analisis) {
  const { indicadores, rms, espectro } = analisis;

  console.log('--- Análisis ---');
  console.log(
    'RMS        :', rms.totalVentanas, 'ventanas de', rms.ventanaMs,
    'ms | variación', rms.coeficienteVariacion
  );
  console.log(
    'Indicadores: cresta', indicadores.factorCresta,
    '| curtosis', indicadores.curtosis
  );
  console.log('Dominante  :', espectro.frecuenciaDominanteHz, 'Hz | centroide', espectro.centroideHz, 'Hz');
  espectro.picos.forEach((p, i) => {
    console.log(`  pico ${i + 1}: ${p.frecuenciaHz} Hz (${p.amplitudDb} dB)`);
  });
  espectro.bandas.forEach((b) => {
    console.log(`  banda ${b.nombre}: ${b.porcentaje} %`);
  });

  const env = analisis.envolvente;
  if (env) {
    console.log(
      'Envolvente :', 'banda', env.bandaHz[0] + '-' + env.bandaHz[1], 'Hz',
      '| curtosis', env.curtosisBanda
    );
    console.log(
      '  dominante:', env.frecuenciaDominanteHz, 'Hz | prominencia',
      env.prominenciaDb, 'dB | armónicos', env.armonicosDetectados
    );
    env.picos.forEach((p, i) => {
      console.log(`  pico ${i + 1}: ${p.frecuenciaHz} Hz (${p.amplitudDb} dB)`);
    });
  }
}

function construirMensaje(resumen, analisis, diagnostico) {
  const f = resumen.formato;
  const canales = f.canalesOriginales === 1 ? 'mono' : `${f.canalesOriginales} canales`;

  let mensaje =
    'audio recibido en node.js\n' +
    `${resumen.duracionSegundos} s · ${f.frecuenciaMuestreoHz} Hz · ${canales}`;

  if (!resumen.valido) {
    mensaje += `\n❌ Audio no válido: ${resumen.errores.join('; ')}`;
  } else if (resumen.advertencias.length > 0) {
    mensaje += `\n⚠ ${resumen.advertencias.join('; ')}`;
  } else {
    mensaje += '\n✅ Señal lista para analizar';
  }

  if (diagnostico) {
    mensaje += `\n📋 ${diagnostico.titulo} (${diagnostico.confianza}%)`;
  }

  if (analisis && analisis.espectro && analisis.espectro.frecuenciaDominanteHz !== null) {
    mensaje += `\n🔊 Frecuencia dominante: ${analisis.espectro.frecuenciaDominanteHz} Hz`;
  }

  const env = analisis && analisis.envolvente;
  if (env) {
    const hayPatron =
      env.frecuenciaDominanteHz !== null &&
      env.prominenciaDb >= CFG_ENVOLVENTE.PROMINENCIA_MINIMA_DB;

    mensaje += hayPatron
      ? `\n📈 Envolvente: pico en ${env.frecuenciaDominanteHz} Hz ` +
        `(${env.prominenciaDb} dB sobre el nivel base)`
      : '\n📈 Envolvente: sin patrón de golpes claro';
  }
  return mensaje;
}

function construirContexto(req) {
  const body = req.body || {};
  let contexto = {};

  if (body.contexto !== undefined && body.contexto !== null && body.contexto !== '') {
    if (typeof body.contexto === 'string') {
      try {
        const parsed = JSON.parse(body.contexto);
        if (parsed && typeof parsed === 'object') contexto = parsed;
      } catch {
        contexto = {};
      }
    } else if (typeof body.contexto === 'object') {
      contexto = { ...body.contexto };
    }
  }

  const CAMPOS_SUELTOS = [
    'tipo', 'edadAnios', 'horasPorDia', 'velocidad',
    'numAspas', 'ultimoMantenimientoDias', 'sintomas', 'basal',
  ];
  for (const campo of CAMPOS_SUELTOS) {
    const valor = body[campo];
    if (valor === undefined || valor === null || valor === '') continue;
    if (typeof valor === 'string' && (campo === 'sintomas' || campo === 'basal')) {
      try {
        contexto[campo] = JSON.parse(valor);
      } catch {
        contexto[campo] = campo === 'sintomas'
          ? valor.split(',').map((s) => s.trim()).filter(Boolean)
          : valor;
      }
    } else {
      contexto[campo] = valor;
    }
  }

  return contexto;
}

function analizarAudio(req, res) {
  if (!req.file) {
    return res.status(400).json({ mensaje: 'no llegó ningún audio' });
  }

  const tamanoKB = Number((req.file.size / 1024).toFixed(1));

  console.log('--------------------------------');
  console.log('Audio recibido en node.js');
  console.log('Tamaño  :', tamanoKB, 'KB (en memoria)');

  try {
    const { resumen, senalNormalizada, frecuenciaMuestreo } =
      prepararSenal(req.file.buffer);

    imprimirEnConsola(resumen);

    let analisis = null;
    if (resumen.valido) {
      analisis = analizarSenal(senalNormalizada, frecuenciaMuestreo);
      imprimirAnalisis(analisis);
    }

    const contexto = construirContexto(req);
    const diagnostico = diagnosticar(resumen, analisis, contexto);

    console.log('--- Diagnóstico ---');
    console.log('Estado   :', diagnostico.estado);
    console.log('Título   :', diagnostico.titulo);
    console.log('Confianza:', diagnostico.confianza + '%');
    if (diagnostico.contextoAplicado) {
      console.log('Contexto :', JSON.stringify(diagnostico.contextoAplicado));
    }
    if (diagnostico.posiblesFallas.length > 0) {
      diagnostico.posiblesFallas.forEach((f) => {
        console.log(`  · ${f.falla}: ${f.probabilidad}%`);
      });
    }

    res.json({
      mensaje: construirMensaje(resumen, analisis, diagnostico),
      tamanoKB,
      ...resumen,
      analisis,
      diagnostico,
    });
  } catch (error) {
    console.log('ERROR al leer el audio:', error.message);
    res.status(422).json({
      mensaje: `audio recibido en node.js, pero no se pudo leer: ${error.message}`,
      valido: false,
    });
  }
}

module.exports = { recibirAudio, analizarAudio, construirContexto };
