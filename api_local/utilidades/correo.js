const nodemailer = require('nodemailer');

let transporte = null;

function configurado() {
  return Boolean(process.env.CORREO_GMAIL && process.env.CORREO_CLAVE_APP);
}

function obtenerTransporte() {
  if (!transporte) {
    transporte = nodemailer.createTransport({
      service: 'gmail',
      auth: {
        user: process.env.CORREO_GMAIL,
        pass: String(process.env.CORREO_CLAVE_APP).replace(/\s+/g, ''),
      },
    });
  }
  return transporte;
}

const TEXTOS = {
  registro: {
    asunto: 'Tu código para activar YaMeroTruena',
    titulo: 'Confirma tu correo',
    cuerpo: 'Escribe este código en la app para activar tu cuenta:',
  },
  recuperar: {
    asunto: 'Tu código para cambiar la contraseña de YaMeroTruena',
    titulo: 'Cambia tu contraseña',
    cuerpo: 'Escribe este código en la app para crear una contraseña nueva:',
  },
};

function escapar(t) {
  return String(t).replace(/[&<>"']/g, (c) => ({
    '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;',
  }[c]));
}

function html({ titulo, cuerpo, codigo, nombre, minutos }) {
  return `<!doctype html><html><body style="margin:0;background:#f2f2f7;font-family:-apple-system,Segoe UI,Roboto,Arial,sans-serif">
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="padding:32px 12px"><tr><td align="center">
<table role="presentation" width="100%" cellspacing="0" cellpadding="0" style="max-width:440px;background:#ffffff;border-radius:16px;padding:32px 28px">
<tr><td style="font-size:15px;font-weight:700;color:#003B78;letter-spacing:-0.2px">YaMeroTruena</td></tr>
<tr><td style="padding-top:20px;font-size:22px;font-weight:700;color:#1c1c1e">${escapar(titulo)}</td></tr>
<tr><td style="padding-top:10px;font-size:15px;line-height:1.45;color:#3c3c43">Hola${nombre ? ' ' + escapar(nombre) : ''}. ${escapar(cuerpo)}</td></tr>
<tr><td align="center" style="padding:24px 0">
<div style="display:inline-block;background:#eef3fa;border-radius:12px;padding:14px 22px;font-size:34px;font-weight:700;letter-spacing:10px;color:#003B78;font-family:Menlo,Consolas,monospace">${codigo}</div>
</td></tr>
<tr><td style="font-size:13px;line-height:1.45;color:#8e8e93">Vence en ${minutos} minutos. Si no fuiste tú, ignora este correo: nadie puede entrar a tu cuenta sin este código.</td></tr>
</table></td></tr></table></body></html>`;
}

async function enviarCodigo({ correo, codigo, proposito, nombre, minutos }) {
  const t = TEXTOS[proposito] || TEXTOS.registro;
  if (!configurado()) {
    console.log(`✉ [SIN GMAIL CONFIGURADO] Código de ${proposito} para ${correo}: ${codigo}`);
    return;
  }
  await obtenerTransporte().sendMail({
    from: `"YaMeroTruena" <${process.env.CORREO_GMAIL}>`,
    to: correo,
    subject: t.asunto,
    text: `${t.titulo}\n\n${t.cuerpo} ${codigo}\n\nVence en ${minutos} minutos. Si no fuiste tú, ignora este correo.`,
    html: html({ ...t, codigo, nombre, minutos }),
  });
}

module.exports = { enviarCodigo, correoConfigurado: configurado };
