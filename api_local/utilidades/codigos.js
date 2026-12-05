const crypto = require('crypto');
const { pool } = require('../bd/conexion');

const MINUTOS_VIGENCIA = 15;
const SEGUNDOS_ENTRE_ENVIOS = 60;
const MAX_ENVIOS_POR_HORA = 6;
const MAX_INTENTOS = 5;

class ErrorCodigo extends Error {
  constructor(status, mensaje, extra = {}) {
    super(mensaje);
    this.status = status;
    this.extra = extra;
  }
}

function huella(correo, proposito, codigo) {
  return crypto
    .createHmac('sha256', process.env.JWT_SECRETO || 'sin-secreto')
    .update(`${correo}:${proposito}:${codigo}`)
    .digest('hex');
}

async function crearCodigo(correo, proposito) {
  const previo = (await pool.query(
    `SELECT enviado, envios_hora, EXTRACT(EPOCH FROM (now() - enviado)) AS hace
       FROM codigos_correo WHERE correo = $1 AND proposito = $2`,
    [correo, proposito],
  )).rows[0];

  let envios = 1;
  if (previo) {
    const hace = Number(previo.hace);
    if (hace < SEGUNDOS_ENTRE_ENVIOS) {
      const espera = Math.ceil(SEGUNDOS_ENTRE_ENVIOS - hace);
      throw new ErrorCodigo(429, `Espera ${espera} s para pedir otro código.`, { espera });
    }
    if (hace < 3600) {
      if (previo.envios_hora >= MAX_ENVIOS_POR_HORA) {
        throw new ErrorCodigo(429, 'Pediste demasiados códigos. Intenta de nuevo en una hora.', {
          espera: Math.ceil(3600 - hace),
        });
      }
      envios = previo.envios_hora + 1;
    }
  }

  const codigo = String(crypto.randomInt(0, 1_000_000)).padStart(6, '0');
  await pool.query(
    `INSERT INTO codigos_correo (correo, proposito, codigo_hash, expira, intentos, enviado, envios_hora)
     VALUES ($1, $2, $3, now() + ($4 || ' minutes')::interval, 0, now(), $5)
     ON CONFLICT (correo, proposito) DO UPDATE
       SET codigo_hash = EXCLUDED.codigo_hash, expira = EXCLUDED.expira,
           intentos = 0, enviado = now(), envios_hora = EXCLUDED.envios_hora`,
    [correo, proposito, huella(correo, proposito, codigo), String(MINUTOS_VIGENCIA), envios],
  );
  return codigo;
}

async function verificarCodigo(correo, proposito, codigo) {
  const limpio = String(codigo || '').replace(/\D/g, '');
  if (limpio.length !== 6) throw new ErrorCodigo(400, 'Escribe los 6 dígitos del código.');

  const fila = (await pool.query(
    `SELECT codigo_hash, intentos, expira < now() AS vencido
       FROM codigos_correo WHERE correo = $1 AND proposito = $2`,
    [correo, proposito],
  )).rows[0];

  if (!fila) throw new ErrorCodigo(400, 'No hay un código activo. Pide uno nuevo.');
  if (fila.vencido) throw new ErrorCodigo(400, 'El código venció. Pide uno nuevo.');
  if (fila.intentos >= MAX_INTENTOS) {
    throw new ErrorCodigo(400, 'Demasiados intentos. Pide un código nuevo.');
  }

  const esperado = Buffer.from(fila.codigo_hash, 'hex');
  const recibido = Buffer.from(huella(correo, proposito, limpio), 'hex');
  if (!crypto.timingSafeEqual(esperado, recibido)) {
    await pool.query(
      'UPDATE codigos_correo SET intentos = intentos + 1 WHERE correo = $1 AND proposito = $2',
      [correo, proposito],
    );
    const quedan = MAX_INTENTOS - fila.intentos - 1;
    throw new ErrorCodigo(400, quedan > 0
      ? `Código incorrecto. Te ${quedan === 1 ? 'queda 1 intento' : `quedan ${quedan} intentos`}.`
      : 'Código incorrecto. Pide un código nuevo.');
  }

  await pool.query('DELETE FROM codigos_correo WHERE correo = $1 AND proposito = $2', [correo, proposito]);
  return true;
}

module.exports = {
  crearCodigo,
  verificarCodigo,
  ErrorCodigo,
  MINUTOS_VIGENCIA,
  SEGUNDOS_ENTRE_ENVIOS,
};
