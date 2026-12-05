const { redondear } = require('../utilidades/matematicas');
const { construirRecomendaciones } = require('./recomendaciones');

const UMBRALES = {
  RMS_SILENCIO_DBFS: -50,
  RMS_DEBIL_DBFS: -42,
  HUELLA_MINIMA: 40,
  HUELLA_DUDOSA: 55,
  HUELLA_CLARA_DEBIL: 80,
  RMS_VENTILADOR_CERCA_DBFS: -32,
  PLANITUD_VENTILADOR: 0.12,
  PLANITUD_MAXIMA_CON_TONOS: 0.35,
  FALLA_AVANZADA: 70,
  FALLA_TEMPRANA: 42,
  CANDIDATO: 25,
};

const clamp = (v, a, b) => Math.max(a, Math.min(b, v));
function fContinua(x, lo, hi) {
  if (typeof x !== 'number' || Number.isNaN(x)) return 0;
  if (hi <= lo) return x >= hi ? 1 : 0;
  return clamp((x - lo) / (hi - lo), 0, 1);
}
const pesoConsistencia = (c) => 0.25 + 0.75 * clamp(c || 0, 0, 1);

const TIPOS_VALIDOS = ['pedestal', 'techo', 'torre', 'mesa', 'pared'];
const VELOCIDADES_VALIDAS = ['baja', 'media', 'alta'];

function aNumero(valor) {
  if (valor === null || valor === undefined || valor === '') return null;
  const n = Number(valor);
  return Number.isFinite(n) ? n : null;
}

function normalizarContexto(entrada) {
  let src = {};
  if (typeof entrada === 'string') {
    try { src = JSON.parse(entrada); } catch { src = {}; }
  } else if (entrada && typeof entrada === 'object') {
    src = entrada;
  }
  const tipoRaw = typeof src.tipo === 'string' ? src.tipo.trim().toLowerCase() : null;
  const velocidadRaw = typeof src.velocidad === 'string' ? src.velocidad.trim().toLowerCase() : null;
  const edadAnios = aNumero(src.edadAnios);
  const horasPorDia = aNumero(src.horasPorDia);
  const ultimoMantenimientoDias = aNumero(src.ultimoMantenimientoDias);
  let numAspas = aNumero(src.numAspas);
  if (numAspas !== null) numAspas = Math.trunc(numAspas);
  if (numAspas !== null && numAspas <= 0) numAspas = null;
  let sintomas = [];
  if (Array.isArray(src.sintomas)) {
    sintomas = src.sintomas.filter((s) => typeof s === 'string').map((s) => s.trim().toLowerCase()).filter(Boolean);
  } else if (typeof src.sintomas === 'string' && src.sintomas.trim() !== '') {
    sintomas = src.sintomas.split(',').map((s) => s.trim().toLowerCase()).filter(Boolean);
  }
  const normalizado = {
    tipo: TIPOS_VALIDOS.includes(tipoRaw) ? tipoRaw : null,
    edadAnios: edadAnios !== null && edadAnios >= 0 ? edadAnios : null,
    horasPorDia: horasPorDia !== null && horasPorDia >= 0 && horasPorDia <= 24 ? horasPorDia : null,
    velocidad: VELOCIDADES_VALIDAS.includes(velocidadRaw) ? velocidadRaw : null,
    numAspas,
    ultimoMantenimientoDias: ultimoMantenimientoDias !== null && ultimoMantenimientoDias >= 0
      ? ultimoMantenimientoDias : null,
    sintomas,
    basal: null,
  };
  normalizado.recibido = Object.entries(normalizado)
    .some(([k, v]) => k !== 'basal' && (Array.isArray(v) ? v.length > 0 : v !== null));
  return normalizado;
}

function construirContextoAplicado(contextoNorm, ajustes) {
  const { recibido, ...resto } = contextoNorm || {};
  return { ...resto, recibido: !!recibido, ajustes: ajustes || [] };
}

function evaluarCalidad(resumen, analisis) {
  const motivos = [];
  let factor = 1;
  const duracion = resumen?.duracionSegundos;
  const rmsDbfs = resumen?.original?.rmsDbfs;
  const saturadasPct = resumen?.original?.saturadasPct;
  const huella = analisis?.huella;

  if (typeof duracion === 'number' && duracion < 4) {
    factor *= 0.7 + 0.3 * fContinua(duracion, 1.5, 4);
    motivos.push(`Grabación corta (${redondear(duracion, 1)} s); con 5–10 s el resultado es más confiable`);
  }
  if (typeof rmsDbfs === 'number' && rmsDbfs < -36) {
    factor *= 0.7 + 0.3 * fContinua(rmsDbfs, -50, -36);
    motivos.push('Sonido débil: acerca el teléfono al motor del ventilador');
  }
  if (typeof saturadasPct === 'number' && saturadasPct > 0.5) {
    factor *= Math.max(0.75, 1 - (saturadasPct - 0.5) * 0.05);
    motivos.push('El sonido se saturó: aleja un poco el teléfono');
  }
  if (huella && huella.vientoPct >= 50) {
    factor *= 1 - 0.35 * fContinua(huella.vientoPct, 50, 95);
    motivos.push('El aire del ventilador está pegando en el micrófono: graba de lado o por detrás del motor');
  }
  if (huella && huella.ventanas >= 3 && huella.ventanasContaminadas > 0) {
    const fr = huella.ventanasContaminadas / huella.ventanas;
    factor *= 1 - 0.4 * fr;
    motivos.push(`Hubo ruidos ajenos (voces, golpes o movimiento) en ${Math.round(fr * 100)}% de la grabación`);
  }
  factor = clamp(redondear(factor, 3), 0.3, 1);
  const nivel = factor >= 0.9 ? 'buena' : factor >= 0.75 ? 'aceptable' : factor >= 0.6 ? 'regular' : 'malo';
  return {
    nivel,
    advertencias: [...motivos],
    factorCalidad: factor,
    motivos,
  };
}

function construirMetricas(resumen, analisis, extras = {}) {
  const h = analisis?.huella || {};
  const f = analisis?.fallas || {};
  const espectro = analisis?.espectro;
  const banda = (n) => espectro?.bandas?.find((b) => b.nombre === n)?.porcentaje ?? null;
  const rod = f.rodamiento || {};
  const des = f.desbalanceo || {};
  const hol = f.holgura || {};
  const dsg = f.desgaste || {};
  const frecuenciaGiroHz = des.frecuenciaHz && des.prominenciaDb >= 10 ? des.frecuenciaHz : null;
  const rpm = frecuenciaGiroHz ? Math.round(frecuenciaGiroHz * 60) : null;
  let aspasEstimadas = null;
  if (h.frecuenciaAspasHz && frecuenciaGiroHz) {
    const r = h.frecuenciaAspasHz / frecuenciaGiroHz;
    if (Math.abs(r - Math.round(r)) < 0.12 && r >= 2 && r <= 7) aspasEstimadas = Math.round(r);
  }
  return {
    huellaVentilador: h.puntuacion ?? null,
    frecuenciaAspasHz: h.frecuenciaAspasHz ?? null,
    armonicosAspas: h.armonicosAspas ?? 0,
    vientoPct: h.vientoPct ?? null,
    estabilidadDb: h.desviacionPerfilDb ?? null,
    frecuenciaImpactoHz: rod.consistencia >= 0.3 ? rod.frecuenciaHz : null,
    prominenciaDb: rod.prominenciaDb ?? null,
    armonicos: rod.armonicos ?? 0,
    curtosisBanda: rod.curtosisBanda ?? null,
    modulacionGiroPct: des.profundidad !== undefined ? redondear(des.profundidad * 100, 1) : null,
    frecuenciaGiroHz,
    rpmEstimadas: rpm,
    aspasEstimadas,
    impulsosPorSegundo: hol.porSegundo !== undefined ? redondear(hol.porSegundo, 1) : null,
    chirridoHz: dsg.chirridoHz ?? null,
    chirridoDb: dsg.chirridoDb ?? null,
    curtosis: analisis?.indicadores?.curtosis ?? null,
    factorCresta: analisis?.indicadores?.factorCresta ?? null,
    energiaGravesPct: banda('graves'),
    energiaAgudosPct: banda('agudos') !== null ? redondear((banda('agudos') || 0) + (banda('muy agudos') || 0), 1) : null,
    variacionRms: analisis?.rms?.coeficienteVariacion ?? null,
    rmsOriginalDbfs: resumen?.original?.rmsDbfs ?? null,
    duracionSegundos: resumen?.duracionSegundos ?? null,
    segmentos: f.segmentos ?? 0,
    segmentosUsados: f.segmentosUsados ?? 0,
    scores: { rodamiento: 0, desbalanceo: 0, holgura: 0, desgaste: 0 },
    maxScore: 0,
    segundoScore: 0,
    margen: 0,
    consistenciaPct: null,
    ...extras,
  };
}

function armarRechazo({ estado, confianza, titulo, descripcion, detalle, consejos, resumen, analisis, contextoNorm }) {
  const base = evaluarCalidad(resumen, analisis);
  const calidad = estado === 'audio_invalido'
    ? { ...base, nivel: 'malo', factorCalidad: Math.min(base.factorCalidad, 0.5) }
    : base;
  const metricas = construirMetricas(resumen, analisis);
  const detalladas = construirRecomendaciones({
    estado, principal: null, metricas, calidad, contexto: contextoNorm, consejos,
  });
  return {
    estado,
    confianza: Math.round(confianza),
    titulo,
    descripcion,
    posiblesFallas: [],
    detalle,
    recomendaciones: detalladas.map((d) => d.texto),
    recomendacionesDetalladas: detalladas,
    calidadGrabacion: calidad,
    metricas,
    contextoAplicado: construirContextoAplicado(contextoNorm, []),
  };
}

const MENSAJES_NO_VENTILADOR = {
  voz: {
    titulo: 'Se escucha voz, no un ventilador',
    descripcion: 'La grabación tiene pausas y cambios de volumen propios de alguien hablando. Graba solo el ventilador, en silencio.',
    consejos: ['Pide silencio mientras grabas', 'Acerca el teléfono al motor del ventilador'],
  },
  musica: {
    titulo: 'Se escucha música, no un ventilador',
    descripcion: 'Hay notas y tonos que cambian todo el tiempo. Apaga la música o la TV y vuelve a grabar.',
    consejos: ['Apaga la música o la televisión', 'Graba cerca del motor del ventilador'],
  },
  tono: {
    titulo: 'Se escucha un tono o pitido',
    descripcion: 'Casi todo el sonido es una sola frecuencia (tono, pitido o silbido). Un ventilador produce un sonido más amplio.',
    consejos: ['Asegúrate de grabar el ventilador encendido', 'Evita tonos de prueba, alarmas o silbidos'],
  },
  ruido_blanco: {
    titulo: 'Se escucha un siseo, no un ventilador',
    descripcion: 'El sonido es un siseo plano y agudo (estática, agua corriendo o aire) sin el patrón de giro de un ventilador.',
    consejos: ['Aléjate de llaves de agua, regaderas o aparatos con estática', 'Graba cerca del motor del ventilador'],
  },
  ambiente: {
    titulo: 'No se distingue un ventilador',
    descripcion: 'Solo se escucha un ruido parejo, como el del lugar (calle, refrigerador u otros aparatos). Si el ventilador está encendido, acerca el teléfono a 10–15 cm del motor y vuelve a grabar.',
    consejos: ['Asegúrate de que el ventilador esté encendido', 'Acerca el teléfono a 10–15 cm del motor'],
  },
  golpes: {
    titulo: 'Se escuchan golpes aislados',
    descripcion: 'La grabación tiene golpes sueltos con silencio entre ellos (aplausos, toques o manipulación del teléfono), no el sonido continuo de un ventilador.',
    consejos: ['No toques el teléfono mientras grabas', 'Apóyalo en una superficie estable cerca del ventilador'],
  },
};

function hayPruebaDeVentilador(h, rmsDb) {
  if (rmsDb >= UMBRALES.RMS_VENTILADOR_CERCA_DBFS) return true;
  const plan = typeof h.planitud === 'number' ? h.planitud : 0;
  if (plan < UMBRALES.PLANITUD_VENTILADOR) return true;
  const tonos = (h.armonicosAspas || 0) >= 2
    || ((h.lineasTonales?.length || 0) > 0 && (h.estabilidadLineas || 0) >= 0.6);
  return tonos && plan < UMBRALES.PLANITUD_MAXIMA_CON_TONOS;
}

function detectarRechazo(resumen, analisis, contextoNorm) {
  const comun = { resumen, analisis, contextoNorm };
  if (!resumen?.valido) {
    return armarRechazo({
      ...comun,
      estado: 'audio_invalido', confianza: 95, titulo: 'Audio no válido',
      descripcion: (resumen?.errores || []).join('. ') || 'El audio no cumple los requisitos mínimos.',
      detalle: (resumen?.errores || []).join('. '),
      consejos: ['Graba al menos 5 segundos', 'Acerca el teléfono al ventilador (10–15 cm)'],
    });
  }
  const h = analisis?.huella;
  if (!h || !analisis?.fallas) {
    return armarRechazo({
      ...comun,
      estado: 'audio_invalido', confianza: 90, titulo: 'No se pudo analizar la señal',
      descripcion: 'La grabación no contiene suficiente información para analizarla.',
      detalle: 'Faltan datos del análisis.',
      consejos: ['Vuelve a grabar 5–10 segundos cerca del ventilador'],
    });
  }
  const rmsDb = resumen?.original?.rmsDbfs ?? 0;
  if (rmsDb <= UMBRALES.RMS_SILENCIO_DBFS) {
    return armarRechazo({
      ...comun,
      estado: 'audio_invalido', confianza: 94, titulo: 'No se detectó sonido',
      descripcion: 'La grabación está casi en silencio o el ventilador está muy lejos.',
      detalle: `Nivel de la grabación: ${rmsDb} dBFS.`,
      consejos: ['Asegúrate de que el ventilador esté encendido', 'Acerca el teléfono al motor (10–15 cm)'],
    });
  }
  if (h.tipoNoVentilador === 'viento') {
    return armarRechazo({
      ...comun,
      estado: 'audio_invalido', confianza: 88, titulo: 'Demasiado viento en el micrófono',
      descripcion: 'El aire del ventilador está golpeando directamente el micrófono y tapa el sonido del motor. Graba desde un costado o por detrás del motor.',
      detalle: `${redondear(h.vientoPct, 0)}% de la energía es viento (< 60 Hz).`,
      consejos: ['Coloca el teléfono a un costado o detrás del motor, fuera del chorro de aire', 'Baja la velocidad del ventilador si el viento es muy fuerte'],
    });
  }
  if (h.tipoNoVentilador && MENSAJES_NO_VENTILADOR[h.tipoNoVentilador]) {
    const m = MENSAJES_NO_VENTILADOR[h.tipoNoVentilador];
    return armarRechazo({
      ...comun,
      estado: 'no_es_ventilador',
      confianza: clamp(72 + (50 - h.puntuacion) * 0.5, 72, 95),
      titulo: m.titulo, descripcion: m.descripcion,
      detalle: h.razones.join(' '),
      consejos: m.consejos,
    });
  }
  if (!hayPruebaDeVentilador(h, rmsDb)) {
    const m = MENSAJES_NO_VENTILADOR.ambiente;
    return armarRechazo({
      ...comun,
      estado: 'no_es_ventilador',
      confianza: h.planitud >= UMBRALES.PLANITUD_MAXIMA_CON_TONOS
        ? 80 + 10 * fContinua(h.planitud, UMBRALES.PLANITUD_MAXIMA_CON_TONOS, 0.55)
        : 60 + 15 * fContinua(h.planitud, UMBRALES.PLANITUD_VENTILADOR, UMBRALES.PLANITUD_MAXIMA_CON_TONOS),
      titulo: m.titulo, descripcion: m.descripcion,
      detalle: `Nivel ${rmsDb} dBFS. Es un ruido parejo, sin el sonido del aire de las aspas ni el zumbido de un motor.`,
      consejos: m.consejos,
    });
  }
  if (rmsDb <= UMBRALES.RMS_DEBIL_DBFS && h.puntuacion < UMBRALES.HUELLA_CLARA_DEBIL) {
    return armarRechazo({
      ...comun,
      estado: 'audio_invalido', confianza: 85, titulo: 'Señal demasiado débil',
      descripcion: 'El sonido es muy bajo y no se distingue con claridad el ventilador.',
      detalle: `Nivel de la grabación: ${rmsDb} dBFS · huella de ventilador ${h.puntuacion}/100.`,
      consejos: ['Acerca el teléfono al motor del ventilador (10–15 cm)', 'Graba en un lugar más silencioso'],
    });
  }
  if (h.puntuacion < UMBRALES.HUELLA_MINIMA) {
    return armarRechazo({
      ...comun,
      estado: 'no_es_ventilador',
      confianza: clamp(65 + (UMBRALES.HUELLA_MINIMA - h.puntuacion), 65, 90),
      titulo: 'No se reconoce un ventilador',
      descripcion: 'El sonido no tiene las características de un ventilador en marcha (sonido continuo y estable, con el tono de las aspas).',
      detalle: `Huella de ventilador ${h.puntuacion}/100. ${h.razones.join(' ')}`.trim(),
      consejos: ['Graba 5–10 segundos a 10–15 cm del motor, sin mover el teléfono', 'Evita voces, música u otros aparatos sonando'],
    });
  }
  return null;
}

function puntuarFallas(f) {
  const rod = f.rodamiento; const des = f.desbalanceo; const hol = f.holgura; const dsg = f.desgaste;

  const sevRod = fContinua(rod.prominenciaDb, 10, 20) * 40
    + fContinua(rod.armonicos, 1, 3) * 25
    + fContinua(rod.curtosisBanda, 3.5, 25) * 35;
  const sevDes = fContinua(des.profundidad, 0.055, 0.14) * 60
    + fContinua(des.prominenciaDb, 10, 16) * 40;
  const sevHol = fContinua(hol.porSegundo, 1, 5) * 60
    + fContinua(hol.irregularidad, 0.3, 0.7) * 20
    + fContinua(hol.intensidadDb, 10, 16) * 20;
  let sevDsg = fContinua(dsg.chirridoDb, 10, 20) * 80
    + fContinua(dsg.relacionAgudosDb, -12, -2) * 20;
  const banda = rod.bandaHz;
  if (dsg.chirridoHz && banda && rod.consistencia >= 0.5 && rod.armonicos >= 2
    && dsg.chirridoHz >= banda[0] * 0.9 && dsg.chirridoHz <= banda[1] * 1.1) {
    sevDsg *= 0.4;
  }

  return [
    { tipo: 'rodamiento', falla: 'Falla de rodamiento', score: sevRod * pesoConsistencia(rod.consistencia), consistencia: rod.consistencia },
    { tipo: 'desbalanceo', falla: 'Desbalanceo de aspas', score: sevDes * pesoConsistencia(des.consistencia), consistencia: des.consistencia },
    { tipo: 'holgura', falla: 'Holgura o pieza suelta', score: sevHol * pesoConsistencia(hol.consistencia), consistencia: hol.consistencia },
    { tipo: 'desgaste', falla: 'Desgaste o falta de lubricación', score: sevDsg * pesoConsistencia(dsg.consistencia), consistencia: dsg.consistencia },
  ];
}

function textosFalla(tipo, estado, f, metricas) {
  const avanzada = estado === 'falla_avanzada';
  switch (tipo) {
    case 'rodamiento': {
      const fr = f.rodamiento.frecuenciaHz;
      return {
        titulo: 'Falla de rodamiento',
        descripcion: avanzada
          ? 'Se escuchan golpeteos rápidos y regulares que vienen del rodamiento del motor. Es el sonido típico de una pista o balín dañado.'
          : 'Se detectan golpeteos débiles y regulares en el rodamiento del motor. Puede ser un daño que empieza o falta de lubricación.',
        detalle: [
          fr ? `Impactos a ≈ ${redondear(fr, 0)} por segundo` : null,
          `${f.rodamiento.armonicos} armónico(s)`,
          `prominencia ${redondear(f.rodamiento.prominenciaDb, 1)} dB`,
          `presente en ${Math.round(f.rodamiento.consistencia * 100)}% de la grabación`,
        ].filter(Boolean).join(' · '),
      };
    }
    case 'desbalanceo':
      return {
        titulo: 'Desbalanceo de aspas',
        descripcion: avanzada
          ? 'El sonido del aire sube y baja con cada vuelta: las aspas giran desbalanceadas. Suele deberse a polvo acumulado, un aspa doblada o tornillos flojos en el aspa.'
          : 'El sonido pulsa ligeramente con cada vuelta, señal de un desbalanceo leve de las aspas (polvo, un aspa desalineada).',
        detalle: [
          `Pulsación de ${redondear(f.desbalanceo.profundidad * 100, 0)}% por vuelta`,
          metricas.rpmEstimadas ? `≈ ${metricas.rpmEstimadas} rpm` : null,
          `presente en ${Math.round(f.desbalanceo.consistencia * 100)}% de la grabación`,
        ].filter(Boolean).join(' · '),
      };
    case 'holgura':
      return {
        titulo: 'Holgura o pieza suelta',
        descripcion: avanzada
          ? 'Se escuchan golpeteos irregulares, como de una pieza suelta que vibra: tornillos flojos, la rejilla, la base o una cubierta.'
          : 'Hay algunos golpeteos irregulares, posible pieza o tornillo que empieza a aflojarse.',
        detalle: [
          `${redondear(f.holgura.porSegundo, 1)} golpes por segundo`,
          `presente en ${Math.round(f.holgura.consistencia * 100)}% de la grabación`,
        ].join(' · '),
      };
    default:
      return {
        titulo: 'Desgaste o falta de lubricación',
        descripcion: avanzada
          ? 'Se escucha un chirrido agudo constante, típico de un rodamiento seco o un roce metálico. Conviene lubricar o revisar el motor pronto.'
          : 'Hay un chirrido agudo leve, señal de que el motor empieza a necesitar lubricación.',
        detalle: [
          f.desgaste.chirridoHz ? `Chirrido en ≈ ${redondear(f.desgaste.chirridoHz, 0)} Hz` : null,
          `sobresale ${redondear(f.desgaste.chirridoDb, 1)} dB`,
          `presente en ${Math.round(f.desgaste.consistencia * 100)}% de la grabación`,
        ].filter(Boolean).join(' · '),
      };
  }
}

function diagnosticar(resumen, analisis, contexto = {}) {
  const contextoNorm = normalizarContexto(contexto);
  const ajustes = [];

  const rechazo = detectarRechazo(resumen, analisis, contextoNorm);
  if (rechazo) return { ...rechazo, graficas: analisis?.graficas ?? null };

  const h = analisis.huella;
  const f = analisis.fallas;
  const calidad = evaluarCalidad(resumen, analisis);

  const candidatos = puntuarFallas(f);
  if (contextoNorm.ultimoMantenimientoDias !== null && contextoNorm.ultimoMantenimientoDias < 30) {
    for (const c of candidatos) if (c.tipo === 'desgaste' || c.tipo === 'desbalanceo') c.score *= 0.85;
    ajustes.push(`Mantenimiento hace ${contextoNorm.ultimoMantenimientoDias} días: desgaste y desbalanceo ×0.85.`);
  }
  candidatos.forEach((c) => { c.score = clamp(c.score, 0, 100); });
  candidatos.sort((a, b) => b.score - a.score);
  const principal = candidatos[0];
  const segundo = candidatos[1];
  const maxScore = principal.score;
  const margen = maxScore - segundo.score;

  let umbralTemprana = UMBRALES.FALLA_TEMPRANA;
  if (principal.tipo === 'desgaste' && contextoNorm.edadAnios !== null && contextoNorm.edadAnios > 5) {
    umbralTemprana = 38;
    ajustes.push('Más de 5 años: umbral de desgaste 42 → 38.');
  }

  const inestable = h.rangoDinamicoDb > 15 || h.concentracionPct > 40 || h.desviacionPerfilDb > 2.5;
  const huellaDudosa = h.puntuacion < UMBRALES.HUELLA_DUDOSA;

  let estado;
  if (maxScore >= UMBRALES.FALLA_AVANZADA) estado = 'falla_avanzada';
  else if (maxScore >= umbralTemprana) estado = 'falla_temprana';
  else estado = 'sano';

  const zonaGris = maxScore >= 30 && maxScore < UMBRALES.FALLA_AVANZADA;
  const indeterminado = (zonaGris && (huellaDudosa || calidad.nivel === 'malo' || inestable))
    || (estado !== 'sano' && principal.consistencia < 0.34 && maxScore < 80);

  const fHuella = clamp(0.7 + (0.3 * (h.puntuacion - UMBRALES.HUELLA_MINIMA)) / 40, 0.7, 1);
  const fEstable = inestable ? 0.85 : 1;
  let confianza;
  if (indeterminado) {
    estado = 'indeterminado';
    confianza = clamp(35 + maxScore * 0.25, 35, 55) * calidad.factorCalidad;
  } else if (estado === 'sano') {
    const limpias = f.segmentos > 0 ? f.segmentosUsados / f.segmentos : 1;
    confianza = (95 - maxScore * 0.6) * (0.85 + 0.15 * limpias)
      * calidad.factorCalidad * fHuella * fEstable;
  } else {
    let base = 60 + (maxScore - umbralTemprana) * 0.8;
    if (margen < 10 && segundo.score >= umbralTemprana) base -= 6;
    confianza = base * (0.8 + 0.2 * principal.consistencia) * calidad.factorCalidad * fHuella * fEstable;
    const sintomas = contextoNorm.sintomas;
    if (sintomas.includes('vibracion') && (principal.tipo === 'desbalanceo' || principal.tipo === 'holgura')) {
      confianza += 4;
      ajustes.push('El síntoma "vibración" coincide con lo detectado: confianza +4.');
    }
  }
  confianza = Math.round(clamp(confianza, 5, estado === 'indeterminado' ? 55 : 97));

  const metricas = construirMetricas(resumen, analisis, {
    scores: Object.fromEntries(candidatos.map((c) => [c.tipo, redondear(c.score, 1)])),
    maxScore: redondear(maxScore, 1),
    segundoScore: redondear(segundo.score, 1),
    margen: redondear(margen, 1),
    consistenciaPct: Math.round(principal.consistencia * 100),
  });

  let titulo; let descripcion; let detalle;
  if (estado === 'sano') {
    titulo = 'Sin fallas detectadas';
    descripcion = 'El ventilador suena normal: el giro es parejo y no se detectan golpeteos, pulsaciones ni chirridos.';
    detalle = [
      h.frecuenciaAspasHz ? `Tono de aspas en ${redondear(h.frecuenciaAspasHz, 0)} Hz con ${h.armonicosAspas} armónicos` : null,
      metricas.rpmEstimadas ? `≈ ${metricas.rpmEstimadas} rpm` : null,
      `huella de ventilador ${h.puntuacion}/100`,
    ].filter(Boolean).join(' · ');
  } else if (estado === 'indeterminado') {
    titulo = 'Resultado no concluyente';
    descripcion = inestable || calidad.nivel === 'malo'
      ? 'La grabación tiene ruidos o cambios que impiden confirmar el resultado. Vuelve a grabar quieto, en silencio y a 10–15 cm del motor.'
      : `Hay indicios débiles de ${principal.falla.toLowerCase()}, pero no aparecen de forma constante. Vuelve a grabar para confirmarlo.`;
    detalle = `Indicio principal: ${principal.falla} (${redondear(maxScore, 0)}%) · presente en ${Math.round(principal.consistencia * 100)}% de la grabación · calidad ${calidad.nivel}.`;
  } else {
    ({ titulo, descripcion, detalle } = textosFalla(principal.tipo, estado, f, metricas));
    if (segundo.score >= umbralTemprana) {
      descripcion += ` También hay indicios de ${segundo.falla.toLowerCase()} (${redondear(segundo.score, 0)}%).`;
    }
  }

  const posiblesFallas = candidatos
    .filter((c) => c.score >= UMBRALES.CANDIDATO)
    .map((c) => ({ falla: c.falla, probabilidad: redondear(c.score, 1), tipo: c.tipo }));

  const principalRec = estado === 'falla_temprana' || estado === 'falla_avanzada' || estado === 'indeterminado'
    ? { ...principal, probabilidad: redondear(principal.score, 1) } : null;
  const secundariaRec = principalRec && segundo.score >= umbralTemprana ? segundo : null;
  const recomendacionesDetalladas = construirRecomendaciones({
    estado, principal: principalRec, secundaria: secundariaRec, metricas, calidad, contexto: contextoNorm,
  });

  return {
    estado,
    confianza,
    titulo,
    descripcion,
    posiblesFallas,
    detalle,
    recomendaciones: recomendacionesDetalladas.map((r) => r.texto),
    recomendacionesDetalladas,
    calidadGrabacion: calidad,
    metricas,
    contextoAplicado: construirContextoAplicado(contextoNorm, ajustes),
    graficas: {
      ...(analisis.graficas || {}),
      dano: {
        valor: redondear(maxScore, 1),
        temprana: umbralTemprana,
        avanzada: UMBRALES.FALLA_AVANZADA,
        porFalla: Object.fromEntries(candidatos.map((c) => [c.tipo, redondear(c.score, 1)])),
      },
    },
  };
}

module.exports = { diagnosticar, normalizarContexto, evaluarCalidad, fContinua };
