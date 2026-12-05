const express = require('express');
const { pool } = require('../bd/conexion');
const { requiereSesion } = require('./auth');

const router = express.Router();
router.use(requiereSesion);

const LIMITE = 200;

router.get('/analisis', async (req, res, next) => {
  try {
    const r = await pool.query(
      `SELECT registro FROM analisis WHERE usuario_id = $1
       ORDER BY fecha_iso DESC LIMIT $2`,
      [req.usuarioId, LIMITE],
    );
    res.json({ analisis: r.rows.map((f) => f.registro) });
  } catch (e) { next(e); }
});

router.post('/analisis', async (req, res, next) => {
  try {
    const reg = req.body?.registro;
    if (!reg || typeof reg !== 'object' || !reg.fechaIso) {
      return res.status(400).json({ mensaje: 'Registro de análisis inválido.' });
    }
    await pool.query(
      `INSERT INTO analisis (usuario_id, fecha_iso, ventilador_id, estado, titulo, confianza, registro)
       VALUES ($1, $2, $3, $4, $5, $6, $7)
       ON CONFLICT (usuario_id, fecha_iso) DO UPDATE SET registro = EXCLUDED.registro`,
      [
        req.usuarioId,
        String(reg.fechaIso),
        reg.ventiladorId ? String(reg.ventiladorId) : null,
        reg.estado ? String(reg.estado) : null,
        reg.titulo ? String(reg.titulo).slice(0, 200) : null,
        Number.isFinite(reg.confianza) ? Math.round(reg.confianza) : null,
        reg,
      ],
    );
    res.status(201).json({ ok: true });
  } catch (e) { next(e); }
});

router.patch('/analisis/:fechaIso', async (req, res, next) => {
  try {
    const hechas = Array.isArray(req.body?.recomendacionesHechas)
      ? req.body.recomendacionesHechas.map((v) => v === true)
      : null;
    if (!hechas) return res.status(400).json({ mensaje: 'Falta recomendacionesHechas.' });
    const r = await pool.query(
      `UPDATE analisis
       SET registro = jsonb_set(registro, '{recomendacionesHechas}', $3::jsonb)
       WHERE usuario_id = $1 AND fecha_iso = $2`,
      [req.usuarioId, req.params.fechaIso, JSON.stringify(hechas)],
    );
    if (r.rowCount === 0) return res.status(404).json({ mensaje: 'Análisis no encontrado.' });
    res.json({ ok: true });
  } catch (e) { next(e); }
});

router.delete('/analisis/:fechaIso', async (req, res, next) => {
  try {
    await pool.query('DELETE FROM analisis WHERE usuario_id = $1 AND fecha_iso = $2',
      [req.usuarioId, req.params.fechaIso]);
    res.json({ ok: true });
  } catch (e) { next(e); }
});

router.delete('/todo', async (req, res, next) => {
  try {
    await pool.query('DELETE FROM analisis WHERE usuario_id = $1', [req.usuarioId]);
    await pool.query('DELETE FROM ventiladores WHERE usuario_id = $1', [req.usuarioId]);
    res.json({ ok: true });
  } catch (e) { next(e); }
});

router.get('/ventiladores', async (req, res, next) => {
  try {
    const r = await pool.query(
      `SELECT datos FROM ventiladores WHERE usuario_id = $1 ORDER BY actualizado DESC`,
      [req.usuarioId],
    );
    res.json({ ventiladores: r.rows.map((f) => f.datos) });
  } catch (e) { next(e); }
});

router.put('/ventiladores/:id', async (req, res, next) => {
  try {
    const datos = req.body?.ventilador;
    if (!datos || typeof datos !== 'object') {
      return res.status(400).json({ mensaje: 'Ventilador inválido.' });
    }
    datos.ventiladorId = req.params.id;
    await pool.query(
      `INSERT INTO ventiladores (usuario_id, ventilador_id, nombre, datos, actualizado)
       VALUES ($1, $2, $3, $4, now())
       ON CONFLICT (usuario_id, ventilador_id)
       DO UPDATE SET nombre = EXCLUDED.nombre, datos = EXCLUDED.datos, actualizado = now()`,
      [req.usuarioId, req.params.id, String(datos.nombre || 'Mi ventilador').slice(0, 120), datos],
    );
    res.json({ ok: true });
  } catch (e) { next(e); }
});

module.exports = { router };
