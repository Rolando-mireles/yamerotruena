const { Pool } = require('pg');

const pool = new Pool({
  connectionString: process.env.DATABASE_URL,
  max: 5,
});

const ESQUEMA = `
CREATE TABLE IF NOT EXISTS usuarios (
  id              SERIAL PRIMARY KEY,
  nombre          VARCHAR(120) NOT NULL,
  correo          VARCHAR(160) NOT NULL UNIQUE,
  contrasena_hash VARCHAR(100) NOT NULL,
  creado          TIMESTAMPTZ  NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS ventiladores (
  usuario_id     INTEGER     NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
  ventilador_id  VARCHAR(80) NOT NULL,
  nombre         VARCHAR(120) NOT NULL,
  datos          JSONB       NOT NULL,
  actualizado    TIMESTAMPTZ NOT NULL DEFAULT now(),
  PRIMARY KEY (usuario_id, ventilador_id)
);

CREATE TABLE IF NOT EXISTS analisis (
  id              SERIAL PRIMARY KEY,
  usuario_id      INTEGER     NOT NULL REFERENCES usuarios(id) ON DELETE CASCADE,
  fecha_iso       VARCHAR(40) NOT NULL,
  ventilador_id   VARCHAR(80),
  estado          VARCHAR(40),
  titulo          VARCHAR(200),
  confianza       INTEGER,
  registro        JSONB       NOT NULL,
  creado          TIMESTAMPTZ NOT NULL DEFAULT now(),
  UNIQUE (usuario_id, fecha_iso)
);
CREATE INDEX IF NOT EXISTS idx_analisis_usuario ON analisis (usuario_id, fecha_iso DESC);

ALTER TABLE usuarios ADD COLUMN IF NOT EXISTS verificado BOOLEAN NOT NULL DEFAULT TRUE;
ALTER TABLE usuarios ALTER COLUMN verificado SET DEFAULT FALSE;
ALTER TABLE usuarios ADD COLUMN IF NOT EXISTS google_id VARCHAR(64);
ALTER TABLE usuarios ALTER COLUMN contrasena_hash DROP NOT NULL;
CREATE UNIQUE INDEX IF NOT EXISTS idx_usuarios_google ON usuarios (google_id);

CREATE TABLE IF NOT EXISTS codigos_correo (
  correo       VARCHAR(160) NOT NULL,
  proposito    VARCHAR(20)  NOT NULL,
  codigo_hash  VARCHAR(64)  NOT NULL,
  expira       TIMESTAMPTZ  NOT NULL,
  intentos     INTEGER      NOT NULL DEFAULT 0,
  enviado      TIMESTAMPTZ  NOT NULL DEFAULT now(),
  envios_hora  INTEGER      NOT NULL DEFAULT 1,
  PRIMARY KEY (correo, proposito)
);
`;

async function prepararBaseDeDatos() {
  if (!process.env.DATABASE_URL) {
    console.log('⚠ Sin DATABASE_URL: login e historial deshabilitados (solo análisis).');
    return false;
  }
  await pool.query(ESQUEMA);
  console.log('Base de datos lista (tablas verificadas).');
  return true;
}

module.exports = { pool, prepararBaseDeDatos };
