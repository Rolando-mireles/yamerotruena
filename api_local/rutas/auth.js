const express = require('express');
const bcrypt = require('bcryptjs');
const jwt = require('jsonwebtoken');
const { OAuth2Client } = require('google-auth-library');
const { pool } = require('../bd/conexion');
const { enviarCodigo } = require('../utilidades/correo');
const {
  crearCodigo, verificarCodigo, ErrorCodigo, MINUTOS_VIGENCIA, SEGUNDOS_ENTRE_ENVIOS,
} = require('../utilidades/codigos');

const router = express.Router();
const DURACION_SESION = '30d';

function secreto() {
  const s = process.env.JWT_SECRETO;
  if (!s || s.length < 16) throw new Error('Falta JWT_SECRETO en .env (mínimo 16 caracteres)');
  return s;
}

function crearToken(usuario) {
  return jwt.sign({ id: usuario.id }, secreto(), { expiresIn: DURACION_SESION });
}

function usuarioPublico(u) {
  return {
    id: u.id,
    nombre: u.nombre,
    correo: u.correo,
    creado: u.creado,
    conGoogle: Boolean(u.google_id),
    tieneContrasena: Boolean(u.contrasena_hash),
  };
}

function sesion(u) {
  return { token: crearToken(u), usuario: usuarioPublico(u) };
}

const CORREO_VALIDO = /^[^@\s]+@[^@\s]+\.[^@\s]{2,}$/;
const normalizarCorreo = (c) => String(c || '').trim().toLowerCase();

function requiereSesion(req, res, next) {
  const encabezado = req.headers.authorization || '';
  const token = encabezado.startsWith('Bearer ') ? encabezado.slice(7) : null;
  if (!token) return res.status(401).json({ mensaje: 'Inicia sesión para continuar.' });
  try {
    req.usuarioId = jwt.verify(token, secreto()).id;
    next();
  } catch {
    res.status(401).json({ mensaje: 'Tu sesión expiró. Vuelve a iniciar sesión.' });
  }
}

function manejar(handler) {
  return async (req, res, next) => {
    try {
      await handler(req, res);
    } catch (e) {
      if (e instanceof ErrorCodigo) {
        return res.status(e.status).json({ mensaje: e.message, ...e.extra });
      }
      if (e && (e.code === 'EAUTH' || e.code === 'EENVELOPE' || e.code === 'ECONNECTION' || e.responseCode)) {
        console.error('No se pudo enviar el correo:', e.message);
        return res.status(502).json({
          mensaje: 'No pudimos enviar el correo. Revisa que esté bien escrito e intenta de nuevo.',
        });
      }
      next(e);
    }
  };
}

async function buscarPorCorreo(correo) {
  return (await pool.query('SELECT * FROM usuarios WHERE correo = $1', [correo])).rows[0];
}

async function mandarCodigo(u, proposito, { toleraEspera = false } = {}) {
  try {
    const codigo = await crearCodigo(u.correo, proposito);
    await enviarCodigo({
      correo: u.correo, codigo, proposito, nombre: u.nombre?.split(/\s+/)[0], minutos: MINUTOS_VIGENCIA,
    });
    return SEGUNDOS_ENTRE_ENVIOS;
  } catch (e) {
    if (toleraEspera && e instanceof ErrorCodigo && e.status === 429) return e.extra.espera ?? 0;
    throw e;
  }
}

function pendiente(res, u, espera, status = 202) {
  return res.status(status).json({
    pendienteVerificacion: true,
    correo: u.correo,
    espera,
    mensaje: `Te enviamos un código a ${u.correo}. Escríbelo para activar tu cuenta.`,
  });
}

router.post('/registro', manejar(async (req, res) => {
  const nombre = String(req.body?.nombre || '').trim();
  const correo = normalizarCorreo(req.body?.correo);
  const contrasena = String(req.body?.contrasena || '');
  if (nombre.length < 2) return res.status(400).json({ mensaje: 'Escribe tu nombre.' });
  if (!CORREO_VALIDO.test(correo)) return res.status(400).json({ mensaje: 'Correo no válido.' });
  if (contrasena.length < 6) return res.status(400).json({ mensaje: 'La contraseña debe tener al menos 6 caracteres.' });

  const hash = await bcrypt.hash(contrasena, 10);
  let u = await buscarPorCorreo(correo);
  if (u && u.verificado) {
    return res.status(409).json({
      mensaje: u.contrasena_hash
        ? 'Ya existe una cuenta con ese correo. Inicia sesión.'
        : 'Ese correo ya entra con Google. Usa el botón "Continuar con Google".',
    });
  }
  if (u) {
    u = (await pool.query(
      'UPDATE usuarios SET nombre = $1, contrasena_hash = $2 WHERE id = $3 RETURNING *',
      [nombre, hash, u.id],
    )).rows[0];
  } else {
    u = (await pool.query(
      `INSERT INTO usuarios (nombre, correo, contrasena_hash, verificado)
       VALUES ($1, $2, $3, FALSE) RETURNING *`,
      [nombre, correo, hash],
    )).rows[0];
  }
  const espera = await mandarCodigo(u, 'registro', { toleraEspera: true });
  pendiente(res, u, espera);
}));

router.post('/verificar', manejar(async (req, res) => {
  const correo = normalizarCorreo(req.body?.correo);
  const u = await buscarPorCorreo(correo);
  if (!u) return res.status(404).json({ mensaje: 'No hay ninguna cuenta con ese correo.' });
  if (u.verificado) {
    return res.status(409).json({ mensaje: 'Tu correo ya está confirmado. Inicia sesión.' });
  }
  await verificarCodigo(correo, 'registro', req.body?.codigo);
  await pool.query('UPDATE usuarios SET verificado = TRUE WHERE id = $1', [u.id]);
  u.verificado = true;
  res.json(sesion(u));
}));

router.post('/reenviar-codigo', manejar(async (req, res) => {
  const correo = normalizarCorreo(req.body?.correo);
  const proposito = req.body?.proposito === 'recuperar' ? 'recuperar' : 'registro';
  const u = await buscarPorCorreo(correo);
  if (!u) return res.status(404).json({ mensaje: 'No hay ninguna cuenta con ese correo.' });
  if (proposito === 'registro' && u.verificado) {
    return res.status(409).json({ mensaje: 'Tu correo ya está confirmado. Inicia sesión.' });
  }
  const espera = await mandarCodigo(u, proposito);
  res.json({ mensaje: `Te enviamos un código nuevo a ${u.correo}.`, espera });
}));

router.post('/login', manejar(async (req, res) => {
  const correo = normalizarCorreo(req.body?.correo);
  const contrasena = String(req.body?.contrasena || '');
  const u = await buscarPorCorreo(correo);
  if (u && !u.contrasena_hash) {
    return res.status(401).json({
      mensaje: 'Esta cuenta entra con Google. Usa "Continuar con Google" o crea una contraseña con "¿Olvidaste tu contraseña?".',
    });
  }
  const ok = u && (await bcrypt.compare(contrasena, u.contrasena_hash));
  if (!ok) return res.status(401).json({ mensaje: 'Correo o contraseña incorrectos.' });
  if (!u.verificado) {
    const espera = await mandarCodigo(u, 'registro', { toleraEspera: true });
    return pendiente(res, u, espera, 403);
  }
  res.json(sesion(u));
}));

router.post('/recuperar', manejar(async (req, res) => {
  const correo = normalizarCorreo(req.body?.correo);
  if (!CORREO_VALIDO.test(correo)) return res.status(400).json({ mensaje: 'Correo no válido.' });
  const u = await buscarPorCorreo(correo);
  if (!u) return res.status(404).json({ mensaje: 'No hay ninguna cuenta con ese correo.' });
  const espera = await mandarCodigo(u, 'recuperar', { toleraEspera: true });
  res.json({ mensaje: `Te enviamos un código a ${u.correo}.`, correo: u.correo, espera });
}));

router.post('/restablecer', manejar(async (req, res) => {
  const correo = normalizarCorreo(req.body?.correo);
  const nueva = String(req.body?.nueva || '');
  if (nueva.length < 6) return res.status(400).json({ mensaje: 'La contraseña debe tener al menos 6 caracteres.' });
  const u = await buscarPorCorreo(correo);
  if (!u) return res.status(404).json({ mensaje: 'No hay ninguna cuenta con ese correo.' });
  await verificarCodigo(correo, 'recuperar', req.body?.codigo);
  const actualizado = (await pool.query(
    'UPDATE usuarios SET contrasena_hash = $1, verificado = TRUE WHERE id = $2 RETURNING *',
    [await bcrypt.hash(nueva, 10), u.id],
  )).rows[0];
  res.json(sesion(actualizado));
}));

const clienteGoogle = new OAuth2Client();
function idsGoogle() {
  return String(process.env.GOOGLE_CLIENT_IDS || '')
    .split(',').map((s) => s.trim()).filter(Boolean);
}

router.post('/google', manejar(async (req, res) => {
  const audiencia = idsGoogle();
  if (audiencia.length === 0) {
    return res.status(503).json({ mensaje: 'El inicio con Google todavía no está configurado en el servidor.' });
  }
  const idToken = String(req.body?.idToken || '');
  let datos;
  try {
    const ticket = await clienteGoogle.verifyIdToken({ idToken, audience: audiencia });
    datos = ticket.getPayload();
  } catch (e) {
    console.error('idToken de Google rechazado:', e.message);
    return res.status(401).json({ mensaje: 'Google no confirmó tu cuenta. Intenta de nuevo.' });
  }
  const correo = normalizarCorreo(datos?.email);
  if (!datos?.sub || !correo || datos.email_verified === false) {
    return res.status(401).json({ mensaje: 'Tu cuenta de Google no tiene un correo verificado.' });
  }

  let u = (await pool.query('SELECT * FROM usuarios WHERE google_id = $1', [datos.sub])).rows[0];
  if (!u) {
    const existente = await buscarPorCorreo(correo);
    if (existente) {
      u = (await pool.query(
        `UPDATE usuarios SET google_id = $1, verificado = TRUE,
           contrasena_hash = CASE WHEN verificado THEN contrasena_hash ELSE NULL END
         WHERE id = $2 RETURNING *`,
        [datos.sub, existente.id],
      )).rows[0];
    } else {
      const nombre = String(datos.name || correo.split('@')[0]).slice(0, 120);
      u = (await pool.query(
        `INSERT INTO usuarios (nombre, correo, contrasena_hash, verificado, google_id)
         VALUES ($1, $2, NULL, TRUE, $3) RETURNING *`,
        [nombre, correo, datos.sub],
      )).rows[0];
    }
  }
  res.json(sesion(u));
}));

router.get('/yo', requiereSesion, async (req, res, next) => {
  try {
    const r = await pool.query('SELECT * FROM usuarios WHERE id = $1', [req.usuarioId]);
    if (r.rowCount === 0) return res.status(401).json({ mensaje: 'La cuenta ya no existe.' });
    res.json({ usuario: usuarioPublico(r.rows[0]) });
  } catch (e) { next(e); }
});

router.patch('/yo', requiereSesion, async (req, res, next) => {
  try {
    const nombre = String(req.body?.nombre || '').trim();
    if (nombre.length < 2) return res.status(400).json({ mensaje: 'Escribe tu nombre.' });
    const r = await pool.query(
      'UPDATE usuarios SET nombre = $1 WHERE id = $2 RETURNING *',
      [nombre, req.usuarioId],
    );
    res.json({ usuario: usuarioPublico(r.rows[0]) });
  } catch (e) { next(e); }
});

router.post('/cambiar-contrasena', requiereSesion, async (req, res, next) => {
  try {
    const actual = String(req.body?.actual || '');
    const nueva = String(req.body?.nueva || '');
    if (nueva.length < 6) return res.status(400).json({ mensaje: 'La nueva contraseña debe tener al menos 6 caracteres.' });
    const r = await pool.query('SELECT contrasena_hash FROM usuarios WHERE id = $1', [req.usuarioId]);
    const hash = r.rows[0]?.contrasena_hash;
    if (!hash) {
      return res.status(400).json({
        mensaje: 'Tu cuenta entra con Google y no tiene contraseña. Puedes crear una con "¿Olvidaste tu contraseña?".',
      });
    }
    if (!(await bcrypt.compare(actual, hash))) {
      return res.status(400).json({ mensaje: 'La contraseña actual no es correcta.' });
    }
    await pool.query('UPDATE usuarios SET contrasena_hash = $1 WHERE id = $2',
      [await bcrypt.hash(nueva, 10), req.usuarioId]);
    res.json({ mensaje: 'Contraseña actualizada.' });
  } catch (e) { next(e); }
});

module.exports = { router, requiereSesion };
