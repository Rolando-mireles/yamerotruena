require('dotenv').config({ quiet: true });
const express = require('express');
const cors = require('cors');
const compression = require('compression');
const os = require('os');
const path = require('path');
const { PUERTO } = require('./config');
const { recibirAudio, analizarAudio } = require('./rutas/audio');
const { prepararBaseDeDatos } = require('./bd/conexion');
const { router: rutasAuth } = require('./rutas/auth');
const { router: rutasHistorial } = require('./rutas/historial');

const app = express();

app.use(cors());
app.use(compression());
app.set('trust proxy', 1);
app.use(express.json({ limit: '1mb' }));

app.use((req, res, next) => {
  const ip = req.headers['x-forwarded-for'] || req.socket.remoteAddress;
  console.log(`[${new Date().toLocaleTimeString()}] ${req.method} ${req.url} desde ${ip}`);
  next();
});

app.get('/ping', (req, res) => {
  res.json({
    mensaje: 'servidor YaMeroTruena activo',
    estado: 'ok',
    hora: new Date().toISOString()
  });
});

app.post('/analizar-audio', recibirAudio, analizarAudio);

const carpetaWeb = path.join(__dirname, 'web');
app.get('/', (req, res) => res.redirect('/app/'));
app.get('/privacidad', (req, res) => res.sendFile(path.join(__dirname, 'publico', 'privacidad.html')));
app.get('/terminos', (req, res) => res.sendFile(path.join(__dirname, 'publico', 'terminos.html')));
app.use('/app', express.static(carpetaWeb, {
  setHeaders(res, ruta) {
    const archivo = path.basename(ruta);
    if (archivo === 'index.html' || archivo === 'flutter_service_worker.js' ||
        archivo === 'flutter_bootstrap.js' || archivo === 'version.json') {
      res.setHeader('Cache-Control', 'no-cache');
    }
  },
}));

let bdLista = false;
app.use(['/auth', '/historial'], (req, res, next) =>
  bdLista ? next() : res.status(503).json({ mensaje: 'La base de datos no está disponible.' }));
app.use('/auth', rutasAuth);
app.use('/historial', rutasHistorial);

app.use((err, req, res, next) => {
  console.error('Error interno no controlado:', err);
  res.status(500).json({
    mensaje: 'Ocurrió un error en el servidor. Intenta de nuevo.',
    valido: false,
  });
});

function obtenerIpsLocales() {
  const interfaces = os.networkInterfaces();
  const ips = [];
  for (const nombre of Object.keys(interfaces)) {
    for (const iface of interfaces[nombre]) {
      if (iface.family === 'IPv4' && !iface.internal) {
        ips.push({ interfaz: nombre, ip: iface.address });
      }
    }
  }
  return ips;
}

prepararBaseDeDatos()
  .then((ok) => { bdLista = ok; })
  .catch((e) => console.error('No se pudo preparar la base de datos:', e.message));

app.listen(PUERTO, '0.0.0.0', () => {
  console.log(` Servidor  activo en el puerto ${PUERTO}`);
  console.log('----------------------------------------------------');
  console.log('Direcciones disponibles para tu dispositivo Android:');
  const ips = obtenerIpsLocales();
  if (ips.length > 0) {
    ips.forEach(({ interfaz, ip }) => {
      console.log(`   Por Wi-Fi (${interfaz}): http://${ip}:${PUERTO}`);
    });
  } else {
    console.log('   No se detectaron interfaces de red externas.');
  }
  console.log(`   Local en PC:             http://localhost:${PUERTO}`);
  console.log(`   Por cable USB (adb reverse tcp:${PUERTO} tcp:${PUERTO}):`);
  console.log(`     http://127.0.0.1:${PUERTO}`);
  console.log('   Emulador Android:        http://10.0.2.2:3000');
});
