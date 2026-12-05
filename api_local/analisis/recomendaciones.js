const ORDEN_PRIORIDAD = { alta: 0, media: 1, baja: 2 };
const ORDEN_PLAZO = { hoy: 0, 'esta semana': 1, 'este mes': 2, 'proximo mantenimiento': 3 };

const TEXTO_REGRABAR =
  'Vuelve a grabar 5 a 10 segundos a unos 10 cm del motor, sin mover el teléfono';

const NOMBRE_FALLA = {
  rodamiento: 'falla de rodamiento',
  desbalanceo: 'desbalanceo de aspas',
  holgura: 'piezas flojas',
  desgaste: 'desgaste o falta de lubricación',
};

function rec(texto, prioridad, plazo, accion, fallaRelacionada, motivo, categoria, pasos = []) {
  return { texto, prioridad, plazo, accion, fallaRelacionada, motivo, categoria, pasos };
}

function pasoDesconectar(tipo) {
  const p = ['Apaga el ventilador, desconéctalo de la corriente y espera a que las aspas se detengan por completo.'];
  if (tipo === 'techo') {
    p[0] = 'Apaga el ventilador desde el interruptor de pared (y de preferencia baja la pastilla del circuito); espera a que las aspas se detengan.';
    p.push('Usa una escalera estable y pide a alguien que la sostenga.');
  }
  return p;
}

function pasosLubricar(tipo) {
  if (tipo === 'techo') {
    return [
      ...pasoDesconectar(tipo),
      'La mayoría de los ventiladores de techo tienen rodamientos sellados que no se pueden aceitar: si no ves un orificio de lubricación en el motor, no lo desarmes.',
      'Si tiene orificio, pon 2 o 3 gotas de aceite ligero para motor (tipo "3 en 1" o SAE 20) y gira las aspas con la mano.',
      'Si no se puede lubricar y el ruido sigue, el rodamiento se debe cambiar (ver la recomendación de técnico).',
    ];
  }
  if (tipo === 'torre') {
    return [
      ...pasoDesconectar(tipo),
      'En los ventiladores de torre el motor queda dentro de la carcasa: retira los tornillos de la parte trasera para llegar al eje.',
      'Pon 2 o 3 gotas de aceite ligero para motor (tipo "3 en 1" o SAE 20) donde el eje entra al buje y gíralo con la mano.',
      'No uses WD-40: limpia, pero no lubrica y se seca pronto.',
      'Arma de nuevo, déjalo funcionar 10 minutos y vuelve a analizarlo.',
    ];
  }
  return [
    ...pasoDesconectar(tipo),
    'Quita la rejilla delantera y las aspas (la tapa del centro normalmente se desenrosca al revés, en sentido de las manecillas del reloj).',
    'Pon 2 o 3 gotas de aceite ligero para motor (tipo "3 en 1" o SAE 20) en el eje, justo donde entra al motor, y gíralo con la mano para repartirlo.',
    'No uses WD-40: limpia, pero no lubrica y se seca pronto.',
    'Arma de nuevo, déjalo funcionar 10 minutos y vuelve a analizarlo.',
  ];
}

function pasosLimpiarAspas(tipo) {
  return [
    ...pasoDesconectar(tipo),
    'Limpia cada aspa por ambos lados con un trapo húmedo con un poco de jabón: el polvo pesa y desbalancea.',
    'Revisa que ninguna aspa esté doblada, rota o floja y aprieta sus tornillos.',
    tipo === 'techo'
      ? 'Mide la distancia de la punta de cada aspa al techo: todas deben quedar a la misma altura. Si una está más baja, endereza su soporte con cuidado.'
      : 'Revisa que la rejilla no esté golpeada ni roce con las aspas.',
    'Enciéndelo y vuelve a analizarlo para comparar.',
  ];
}

function pasosApretar(tipo) {
  const p = [
    ...pasoDesconectar(tipo),
    'Aprieta los tornillos de la rejilla, de las aspas y de la base o del soporte.',
    'Mueve con la mano cada pieza: nada debe tener juego ni hacer "clac".',
    'Revisa que la rejilla no roce con las aspas y que no haya objetos sueltos dentro.',
  ];
  if (tipo === 'techo') {
    p.push('Revisa también el soporte del techo y la tapa (canopla): un soporte flojo puede hacer que el ventilador se caiga.');
  } else if (tipo === 'pedestal') {
    p.push('Revisa la perilla que fija la altura del tubo y la unión del motor con el tubo.');
  }
  p.push('Enciéndelo y vuelve a analizarlo.');
  return p;
}

const PASOS_TECNICO = [
  'Lleva el ventilador (o solo el motor) a un taller de reparación de electrodomésticos o de embobinado de motores.',
  'Cambiar un rodamiento cuesta poco, pero hay que desarmar el motor y se necesita herramienta especial.',
  'Si el ventilador es económico y tiene muchos años, compara el costo de la reparación con el de uno nuevo.',
];

function recomendacionesPorSintomas(contexto, estado, tipoPrincipal) {
  const lista = [];
  const s = new Set(contexto.sintomas || []);
  const tipo = contexto.tipo;

  if (s.has('olor') || s.has('se calienta')) {
    const que = s.has('olor') && s.has('se calienta')
      ? 'olor extraño y que se calienta'
      : (s.has('olor') ? 'olor extraño' : 'que se calienta');
    lista.push(rec(
      'Deja de usarlo hasta revisarlo: el motor podría estar sobrecalentándose',
      'alta', 'hoy', 'desconectar', null,
      `Marcaste ${que}. Eso no se puede escuchar en la grabación y puede indicar que el motor o el cable se están dañando.`,
      'ventilador',
      [
        ...pasoDesconectar(tipo),
        'Revisa que el cable y la clavija no estén derretidos, flojos ni calientes.',
        'Gira las aspas con la mano: si están duras o frenadas, el motor se fuerza y se calienta (lubricarlo puede ayudar).',
        'Si al encenderlo vuelve el olor a quemado o el motor se pone muy caliente, no lo uses y llévalo a revisar.',
      ],
    ));
  }

  if (s.has('ruido al arrancar') || s.has('pierde velocidad')) {
    const que = [s.has('ruido al arrancar') ? 'ruido al arrancar' : null, s.has('pierde velocidad') ? 'que pierde velocidad' : null]
      .filter(Boolean).join(' y ');
    lista.push(rec(
      'Revisa el capacitor de arranque del motor',
      'media', 'esta semana', 'revisar', null,
      `Marcaste ${que}. La causa más común es un capacitor débil, que no se nota en el sonido`
        + (tipoPrincipal === 'rodamiento' || tipoPrincipal === 'desgaste'
          ? '; también puede ser el rodamiento que frena el giro.' : '.'),
      'ventilador',
      [
        'Señales típicas: tarda en arrancar, solo arranca si empujas las aspas o gira más lento que antes.',
        ...pasoDesconectar(tipo),
        tipo === 'techo'
          ? 'El capacitor es una pieza pequeña (cubo o cilindro negro) dentro de la carcasa, arriba del motor.'
          : 'El capacitor es una pieza pequeña (cilindro o cubo) junto al motor, normalmente detrás de la tapa trasera.',
        'Si está inflado, quemado o con fugas, cámbialo por uno con los mismos µF y voltaje que trae impresos.',
        'Si no te sientes seguro trabajando con electricidad, pide ayuda a un técnico.',
      ],
    ));
  }

  if (s.has('vibracion') && tipoPrincipal !== 'desbalanceo' && tipoPrincipal !== 'holgura'
    && (estado === 'sano' || estado === 'falla_temprana' || estado === 'falla_avanzada' || estado === 'indeterminado')) {
    lista.push(rec(
      'Revisa que la base esté firme y el ventilador bien nivelado',
      'media', 'esta semana', 'revisar', null,
      'Marcaste vibración, pero el sonido no muestra aspas desbalanceadas ni piezas flojas: suele ser la base o el soporte.',
      'ventilador',
      tipo === 'techo'
        ? [...pasoDesconectar(tipo), 'Aprieta los tornillos del soporte del techo y de la canopla.', 'Revisa que todas las aspas queden a la misma altura.']
        : [...pasoDesconectar(tipo), 'Ponlo sobre una superficie plana y firme.', 'Aprieta la base y la unión del tubo o del cuerpo con el motor.'],
    ));
  }
  return lista;
}

function porFalla(tipoFalla, nivel, { metricas, contexto, edad, sinMant, mantConocido, velocidadAlta }) {
  const tipo = contexto.tipo;
  const avanzada = nivel === 'avanzada';
  const lista = [];

  if (tipoFalla === 'rodamiento') {
    const golpes = metricas.frecuenciaImpactoHz
      ? ` (unos ${Math.round(metricas.frecuenciaImpactoHz)} golpecitos por segundo)` : '';
    const viejo = edad !== null && edad >= 6 && sinMant && mantConocido;
    const noLubricable = tipo === 'techo';
    if (avanzada) {
      lista.push(rec(
        tipo === 'techo' || velocidadAlta
          ? 'No lo uses hasta revisarlo, sobre todo a velocidad alta'
          : 'Úsalo lo menos posible y nunca a velocidad alta hasta revisarlo',
        'alta', 'hoy', 'monitorear', 'rodamiento',
        `Se escucha un golpeteo rápido y parejo que viene del rodamiento del motor${golpes}. Con el uso el daño avanza y puede trabar el motor o calentarlo.`,
        'ventilador',
      ));
      if (!noLubricable && !viejo) {
        lista.push(rec(
          'Lubrica el eje del motor',
          'alta', 'hoy', 'lubricar', 'rodamiento',
          !mantConocido
            ? 'La falta de aceite es la causa más común de este ruido y a veces se corrige solo con lubricar.'
            : (sinMant
              ? 'Hace más de un año que no recibe mantenimiento: la falta de aceite es la causa más común de este ruido y a veces se corrige solo con lubricar.'
              : 'Lubricar puede reducir el ruido; si no mejora, el rodamiento ya está dañado.'),
          'ventilador', pasosLubricar(tipo),
        ));
      }
      lista.push(rec(
        noLubricable || viejo
          ? 'Cambia el rodamiento con un técnico'
          : 'Si después de lubricarlo el ruido sigue, cambia el rodamiento con un técnico',
        noLubricable || viejo ? 'alta' : 'media',
        'esta semana', 'tecnico', 'rodamiento',
        viejo
          ? `Con ${edad} años y más de un año sin mantenimiento, lo más probable es que el rodamiento ya esté gastado y aceitarlo no baste.`
          : (noLubricable
            ? 'Los ventiladores de techo suelen tener rodamientos sellados: cuando suenan así, se cambian.'
            : 'Un rodamiento dañado no se repara, se reemplaza.'),
        'ventilador', PASOS_TECNICO,
      ));
    } else {
      lista.push(rec(
        noLubricable ? 'Vigila el ruido y analízalo de nuevo en 2 semanas' : 'Lubrica el eje del motor',
        'media', 'esta semana', noLubricable ? 'monitorear' : 'lubricar', 'rodamiento',
        `Hay indicios leves de golpeteo en el rodamiento${golpes}. Es el momento de atenderlo, antes de que el daño avance.`,
        'ventilador', noLubricable ? [] : pasosLubricar(tipo),
      ));
      if (velocidadAlta) {
        lista.push(rec(
          'Úsalo a velocidad media o baja por ahora',
          'media', 'esta semana', 'monitorear', 'rodamiento',
          'A velocidad alta el rodamiento trabaja más y el desgaste avanza más rápido.',
          'ventilador',
        ));
      }
    }
  }

  if (tipoFalla === 'desbalanceo') {
    const rpm = metricas.rpmEstimadas ? ` (gira a unas ${metricas.rpmEstimadas} vueltas por minuto)` : '';
    lista.push(rec(
      'Limpia y revisa las aspas',
      avanzada ? 'alta' : 'media', avanzada ? 'hoy' : 'esta semana', 'limpiar', 'desbalanceo',
      `El sonido del aire sube y baja con cada vuelta${rpm}, señal de que un aspa pesa más o está desalineada. El polvo acumulado es la causa más común y se corrige fácil.`,
      'ventilador', pasosLimpiarAspas(tipo),
    ));
    if (avanzada) {
      lista.push(rec(
        tipo === 'techo'
          ? 'Si sigue tambaleándose, usa un kit de balanceo de aspas o cambia el juego de aspas'
          : 'Si sigue vibrando después de limpiarlo, cambia el aspa o la hélice dañada',
        'media', 'esta semana', 'reemplazar', 'desbalanceo',
        'Un desbalanceo fuerte desgasta el rodamiento y afloja los tornillos con el tiempo.',
        'ventilador',
        tipo === 'techo'
          ? ['El kit de balanceo trae un clip y pesitas adhesivas; se venden en ferreterías.', 'Pon el clip a la mitad de un aspa, enciéndelo y ve en cuál aspa se reduce el tambaleo.', 'Pega una pesita en esa aspa, en el mismo lugar del clip.']
          : ['Compra la hélice del mismo modelo (diámetro y número de aspas).', 'Una hélice con un aspa rota o deformada no se debe seguir usando.'],
      ));
    }
  }

  if (tipoFalla === 'holgura') {
    const golpes = metricas.impulsosPorSegundo ? ` (unos ${metricas.impulsosPorSegundo} por segundo)` : '';
    const peligroCaida = tipo === 'techo';
    lista.push(rec(
      peligroCaida && avanzada
        ? 'No lo uses hasta apretar el soporte y los tornillos'
        : 'Aprieta tornillos, rejilla y soportes',
      avanzada || peligroCaida ? 'alta' : 'media', avanzada || peligroCaida ? 'hoy' : 'esta semana', 'revisar', 'holgura',
      `Se escuchan golpeteos irregulares${golpes}, típicos de una pieza floja que choca al girar.`
        + (peligroCaida ? ' En un ventilador de techo una pieza floja también es un riesgo de caída.' : ''),
      'ventilador', pasosApretar(tipo),
    ));
  }

  if (tipoFalla === 'desgaste') {
    const ch = metricas.chirridoHz ? ' (un chirrido agudo y constante)' : '';
    lista.push(rec(
      'Lubrica el eje del motor',
      avanzada ? 'alta' : 'media', avanzada ? 'hoy' : 'esta semana', 'lubricar', 'desgaste',
      `Se escucha un roce metálico${ch}, típico de un rodamiento seco. Lubricarlo a tiempo evita que se dañe.`,
      'ventilador', pasosLubricar(tipo),
    ));
    if (avanzada) {
      lista.push(rec(
        'Si el chirrido sigue después de lubricarlo, cambia el rodamiento con un técnico',
        'media', 'esta semana', 'tecnico', 'desgaste',
        'Si el roce continúa con aceite nuevo, el rodamiento ya está gastado.',
        'ventilador', PASOS_TECNICO,
      ));
    }
  }
  return lista;
}

function construirRecomendaciones({
  estado, principal, secundaria = null, metricas = {}, calidad = {}, contexto = {}, consejos = [],
} = {}) {
  const lista = [];
  const tipoPrincipal = principal?.tipo || null;
  const edad = typeof contexto.edadAnios === 'number' ? contexto.edadAnios : null;
  const mant = typeof contexto.ultimoMantenimientoDias === 'number' ? contexto.ultimoMantenimientoDias : null;
  const opciones = {
    metricas,
    contexto,
    edad,
    sinMant: mant === null || mant > 365,
    mantConocido: mant !== null,
    velocidadAlta: contexto.velocidad === 'alta',
  };
  const motivosCalidad = Array.isArray(calidad?.motivos) && calidad.motivos.length > 0
    ? calidad.motivos.join('. ') + '.'
    : null;

  if (estado === 'audio_invalido' || estado === 'no_es_ventilador') {
    const especificos = consejos.length > 0
      ? consejos
      : ['Asegúrate de que el ventilador esté encendido y graba cerca del motor'];
    especificos.forEach((texto, i) => lista.push(rec(
      texto, i === 0 ? 'alta' : 'media', 'hoy', 'volver a grabar', null,
      i === 0 ? 'Con esta grabación no se distingue el sonido del ventilador.' : null,
      'grabacion',
    )));
    lista.push(rec(
      TEXTO_REGRABAR, 'media', 'hoy', 'volver a grabar', null,
      'La app te avisa mientras grabas si estás lejos, hay viento o ruido de fondo.',
      'grabacion',
    ));
    lista.push(...recomendacionesPorSintomas(contexto, estado, null));
    return ordenar(lista);
  }

  if (estado === 'indeterminado') {
    lista.push(rec(
      TEXTO_REGRABAR, 'alta', 'hoy', 'volver a grabar', tipoPrincipal,
      motivosCalidad
        ? `No se pudo confirmar el resultado. ${motivosCalidad}`
        : `Hay indicios débiles de ${NOMBRE_FALLA[tipoPrincipal] || 'una falla'}, pero no aparecen durante toda la grabación.`,
      'grabacion',
    ));
    lista.push(rec(
      'Mientras tanto, limpia las aspas y revisa que no haya tornillos flojos',
      'baja', 'esta semana', 'limpiar', null,
      'Es un mantenimiento sencillo que elimina las causas más comunes de ruido.',
      'ventilador', pasosLimpiarAspas(contexto.tipo),
    ));
    lista.push(...recomendacionesPorSintomas(contexto, estado, tipoPrincipal));
    return ordenar(lista);
  }

  if (estado === 'falla_avanzada' || estado === 'falla_temprana') {
    const nivel = estado === 'falla_avanzada' ? 'avanzada' : 'temprana';
    lista.push(...porFalla(tipoPrincipal, nivel, opciones));
    if (secundaria && secundaria.tipo !== tipoPrincipal) {
      const extra = porFalla(secundaria.tipo, 'temprana', opciones)
        .filter((r) => !lista.some((x) => x.texto === r.texto))
        .slice(0, 1)
        .map((r) => ({
          ...r,
          prioridad: 'media',
          plazo: 'esta semana',
          motivo: `También hay indicios de ${NOMBRE_FALLA[secundaria.tipo]}. ${r.motivo}`,
        }));
      lista.push(...extra);
    }
    lista.push(rec(
      nivel === 'avanzada'
        ? 'Analízalo de nuevo después de la reparación'
        : 'Analízalo de nuevo en 2 semanas para ver si avanza',
      'baja', nivel === 'avanzada' ? 'esta semana' : 'este mes', 'monitorear', tipoPrincipal,
      'Guardar el mismo ventilador en la app te deja comparar si mejoró o empeoró.',
      'ventilador',
    ));
  }

  if (estado === 'sano') {
    lista.push(rec(
      'Límpialo cada 2 o 3 meses para mantenerlo así',
      'baja', 'proximo mantenimiento', 'limpiar', null,
      'Giro parejo, sin golpeteos, pulsaciones ni chirridos. El polvo es lo que más rápido desbalancea las aspas.',
      'ventilador', pasosLimpiarAspas(contexto.tipo),
    ));
    if (edad !== null && edad >= 4 && opciones.sinMant && contexto.tipo !== 'techo') {
      lista.push(rec(
        'Dale una lubricación preventiva',
        'baja', 'este mes', 'lubricar', null,
        opciones.mantConocido
          ? `Suena bien, pero con ${edad} años y más de un año sin mantenimiento, unas gotas de aceite alargan la vida del rodamiento.`
          : `Suena bien; con ${edad} años, si no lo has aceitado, unas gotas alargan la vida del rodamiento.`,
        'ventilador', pasosLubricar(contexto.tipo),
      ));
    }
    lista.push(rec(
      'Vuelve a analizarlo si notas un ruido nuevo, vibración o que gira más lento',
      'baja', 'proximo mantenimiento', 'monitorear', null,
      'Un cambio en el sonido suele ser la primera señal de una falla, antes de que se note a simple vista.',
      'ventilador',
    ));
  }

  lista.push(...recomendacionesPorSintomas(contexto, estado, tipoPrincipal));

  if (calidad && calidad.nivel && calidad.nivel !== 'buena') {
    lista.push(rec(
      `${TEXTO_REGRABAR}, para confirmar el resultado`,
      calidad.nivel === 'malo' ? 'alta' : 'media', 'hoy', 'volver a grabar', null,
      motivosCalidad || 'La grabación no fue del todo limpia.',
      'grabacion',
    ));
  }

  return ordenar(lista);
}

function ordenar(lista) {
  const vistos = new Set();
  return lista
    .filter((r) => (vistos.has(r.texto) ? false : vistos.add(r.texto)))
    .sort((a, b) => (ORDEN_PRIORIDAD[a.prioridad] - ORDEN_PRIORIDAD[b.prioridad])
      || ((a.accion === 'desconectar' ? 0 : 1) - (b.accion === 'desconectar' ? 0 : 1))
      || ((ORDEN_PLAZO[a.plazo] ?? 2) - (ORDEN_PLAZO[b.plazo] ?? 2)));
}

module.exports = { construirRecomendaciones, TEXTO_REGRABAR };
