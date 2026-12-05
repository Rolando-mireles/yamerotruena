#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
touch .env && chmod 600 .env

read -rp "Correo de Gmail que mandará los códigos: " GMAIL
read -rsp "Contraseña de aplicación (16 letras, con o sin espacios): " CLAVE; echo
CLAVE=$(echo "$CLAVE" | tr -d '[:space:]')
if [ ${#CLAVE} -ne 16 ]; then
  echo "La contraseña de aplicación debe tener 16 letras (escribiste ${#CLAVE}). No se guardó nada."
  exit 1
fi

sed -i '/^CORREO_GMAIL=/d;/^CORREO_CLAVE_APP=/d' .env
printf 'CORREO_GMAIL=%s\nCORREO_CLAVE_APP=%s\n' "$GMAIL" "$CLAVE" >> .env
echo "Guardado en .env."

echo "Probando la conexión con Gmail..."
node -e "
require('dotenv').config({ quiet: true });
const n = require('nodemailer');
n.createTransport({ service: 'gmail', auth: { user: process.env.CORREO_GMAIL, pass: process.env.CORREO_CLAVE_APP } })
  .verify()
  .then(() => console.log('✔ Gmail aceptó la cuenta. Ya se pueden mandar códigos.'))
  .catch((e) => { console.log('✘ Gmail rechazó la cuenta: ' + e.message); process.exit(1); });
"
pm2 restart yamerotruena --update-env >/dev/null && echo "Servidor reiniciado con el correo nuevo."
