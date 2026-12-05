#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."

echo "== 1/4 Dependencias de Node"
npm ci --omit=dev

echo "== 2/4 Archivo .env"
if [ ! -f .env ]; then
  read -rsp "Contraseña de la base de datos (usuario ymt_app): " PASS_BD; echo
  SECRETO=$(node -e "console.log(require('crypto').randomBytes(32).toString('hex'))")
  cat > .env <<EOF
PUERTO=3000
DATABASE_URL=postgres://ymt_app:${PASS_BD}@localhost:5432/yamerotruena
JWT_SECRETO=${SECRETO}
EOF
  chmod 600 .env
  echo "   .env creado (solo lo puede leer tu usuario)."
else
  echo "   .env ya existe, no se modifica."
fi

echo "== 3/4 Nginx"
sudo cp despliegue/yamerotruena.nginx.conf /etc/nginx/sites-available/yamerotruena
sudo ln -sf /etc/nginx/sites-available/yamerotruena /etc/nginx/sites-enabled/yamerotruena
sudo rm -f /etc/nginx/sites-enabled/default
sudo nginx -t
sudo systemctl reload nginx

echo "== 4/4 PM2 (Node siempre encendido)"
if pm2 describe yamerotruena >/dev/null 2>&1; then
  pm2 restart yamerotruena --update-env
else
  pm2 start server.js --name yamerotruena
fi
pm2 save
sudo env PATH="$PATH:/usr/bin" pm2 startup systemd -u "$USER" --hp "$HOME" >/dev/null
sleep 2
echo
echo "Prueba local:"
curl -s http://127.0.0.1:3000/ping; echo
pm2 logs yamerotruena --lines 8 --nostream
