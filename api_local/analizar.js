const fs = require('fs');
const path = require('path');
const { prepararSenal } = require('./senal/prepararSenal');
const { analizarSenal } = require('./analisis/analizarSenal');
const { diagnosticar } = require('./analisis/diagnostico');

function imprimirEnvolvente(env) {
  console.log('\nEnvolvente y su espectro');
  if (!env) {
    console.log('No disponible (frecuencia de muestreo demasiado baja o señal corta)');
    return;
  }

  console.log('Banda elegida   :', env.bandaHz[0], '-', env.bandaHz[1], 'Hz',
    ' (curtosis de la banda:', env.curtosisBanda + ')');
  console.log('Resolución      :', env.resolucionHz, 'Hz | segmentos', env.segmentos);
  console.log('Modulación      :', env.modulacionPct, '% (profundidad de modulación de 5 a 500 Hz)');
  if (env.sinModulacion) {
    console.log('Sin golpes ni modulación en esta banda: no hay patrón que analizar');
    return;
  }
  console.log('Frecuencia dominante:', env.frecuenciaDominanteHz, 'Hz');
  console.log('Prominencia     :', env.prominenciaDb, 'dB sobre el nivel base');
  console.log('Armónicos       :', env.armonicosDetectados, 'detectados (2x, 3x, 4x, 5x)');
  console.log('Picos de la envolvente:');
  env.picos.forEach((p, i) => {
    console.log(`  ${i + 1}. ${String(p.frecuenciaHz).padStart(7)} Hz   amplitud ${p.amplitud}  (${p.amplitudDb} dB)`);
  });
}

function imprimirDiagnostico(diagnostico) {
  console.log('\n--- Diagnóstico ---');
  console.log('Estado    :', diagnostico.estado);
  console.log('Confianza :', diagnostico.confianza + '%');
  console.log('Título    :', diagnostico.titulo);
  console.log('Detalle   :', diagnostico.detalle || '(sin detalle)');
  if (diagnostico.posiblesFallas && diagnostico.posiblesFallas.length > 0) {
    console.log('Fallas posibles:');
    diagnostico.posiblesFallas.forEach((f) => {
      console.log(`  · ${f.falla}: ${f.probabilidad}%`);
    });
  }
  if (diagnostico.metricas) {
    const m = diagnostico.metricas;
    console.log(
      'Métricas  : margen', m.margen + '%', '| familias', m.familias,
      '| envolvente', m.envolventeDisponible ? 'disponible' : 'no disponible',
      '| rodamiento confirmado:', m.rodamientoConfirmado ? 'sí' : 'no'
    );
  }
  if (diagnostico.calidadGrabacion) {
    const c = diagnostico.calidadGrabacion;
    console.log('Calidad   :', c.nivel, '| factor', c.factorCalidad);
    (c.motivos || []).forEach((motivo) => console.log('  AVISO     :', motivo));
  }
  if (diagnostico.contextoAplicado && diagnostico.contextoAplicado.ajustes) {
    diagnostico.contextoAplicado.ajustes.forEach((a) => console.log('  CONTEXTO  :', a));
  }
  console.log('Recomendaciones:');
  (diagnostico.recomendaciones || []).forEach((r) => console.log('  ·', r));
}

function imprimirResultado(ruta) {
  console.log('\n================================================');
  console.log('Archivo:', path.basename(ruta));
  console.log('================================================');

  const buffer = fs.readFileSync(ruta);
  const { senalNormalizada, frecuenciaMuestreo, resumen } = prepararSenal(buffer);

  console.log('Formato   :', resumen.formato.tipo, '|', resumen.formato.frecuenciaMuestreoHz, 'Hz |',
    resumen.formato.canalesOriginales, 'canal(es)');
  console.log('Duración  :', resumen.duracionSegundos, 's |', resumen.totalMuestras, 'muestras');
  console.log('Válido    :', resumen.valido ? 'SÍ' : 'NO');
  resumen.errores.forEach((e) => console.log('  ERROR      :', e));
  resumen.advertencias.forEach((a) => console.log('  ADVERTENCIA:', a));

  if (!resumen.valido) {
    imprimirDiagnostico(diagnosticar(resumen, null));
    return;
  }

  const { indicadores, rms, espectro, envolvente } = analizarSenal(senalNormalizada, frecuenciaMuestreo);

  console.log('\n--- Indicadores de la señal ---');
  console.log('RMS global     :', indicadores.rmsGlobal);
  console.log('Pico           :', indicadores.pico);
  console.log('Factor de cresta:', indicadores.factorCresta, ' (sinusoide pura = 1.41)');
  console.log('Curtosis       :', indicadores.curtosis, ' (ruido = 3, sinusoide = 1.5)');

  console.log('\n--- RMS por ventanas de', rms.ventanaMs, 'ms ---');
  console.log('Ventanas       :', rms.totalVentanas);
  console.log('Promedio       :', rms.promedio);
  console.log('Máximo / mínimo:', rms.maximo, '/', rms.minimo);
  console.log('Variación      :', rms.coeficienteVariacion, ' (0 = nivel constante)');

  console.log('\n--- Espectro (FFT', espectro.tamanoFft, '| resolución', espectro.resolucionHz,
    'Hz | segmentos', espectro.segmentos, ') ---');
  console.log('Frecuencia dominante:', espectro.frecuenciaDominanteHz, 'Hz');
  console.log('Centroide espectral :', espectro.centroideHz, 'Hz');
  console.log('Picos principales:');
  espectro.picos.forEach((p, i) => {
    console.log(`  ${i + 1}. ${String(p.frecuenciaHz).padStart(8)} Hz   amplitud ${p.amplitud}  (${p.amplitudDb} dB)`);
  });
  console.log('Energía por bandas:');
  espectro.bandas.forEach((b) => {
    const barra = '█'.repeat(Math.round(b.porcentaje / 4));
    console.log(`  ${b.nombre.padEnd(11)} ${String(b.porcentaje).padStart(5)} %  ${barra}`);
  });

  imprimirEnvolvente(envolvente);

  imprimirDiagnostico(diagnosticar(resumen, { indicadores, rms, espectro, envolvente }));
}

const archivos = process.argv.slice(2);

if (archivos.length === 0) {
  console.log('Uso: node analizar.js archivo1.wav [archivo2.wav ...]');
  process.exit(1);
}

for (const ruta of archivos) {
  try {
    imprimirResultado(ruta);
  } catch (error) {
    console.log(`\nNo se pudo analizar ${ruta}: ${error.message}`);
  }
}