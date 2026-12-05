# YaMeroTruena — Despliegue del servidor

## Ficha técnica (lista del proyecto)

| Requisito | Valor |
|---|---|
| **Proveedor** | Microsoft Azure (suscripción Azure for Students) |
| **VPS** | Máquina virtual `yamerotruena-server`, Ubuntu Server 24.04 LTS, tamaño Standard_B2ats_v2 (2 vCPU, 1 GB RAM + 2 GB swap), región West US 2 |
| **Nombre de dominio** | `yamerotruena.westus2.cloudapp.azure.com` |
| **Servicio de nombre de dominio (DNS)** | Azure DNS (etiqueta de nombre DNS de la IP pública) |
| **Puertos** | 22 (SSH), 80 (HTTP → redirige a HTTPS), 443 (HTTPS). Internos sin exponer: 3000 (Node.js), 5432 (PostgreSQL) |
| **Firewall** | Dos capas: Grupo de seguridad de red de Azure (22, 80, 443) + UFW en Ubuntu (22, 80, 443) |
| **Conexión por terminal** | SSH con llave ed25519: `ssh ymtadmin@yamerotruena.westus2.cloudapp.azure.com` |
| **Usuario** | `ymtadmin` (administrador con sudo). Base de datos: usuario `ymt_app` |
| **Contraseña** | Usuario del sistema con contraseña para `sudo`; acceso SSH solo con llave. PostgreSQL con contraseña propia guardada en `.env` (permisos 600) |
| **HTTPS** | Certificado gratuito de Let's Encrypt (certbot), renovación automática |

## Arquitectura

```
App Android ──HTTPS 443──► Nginx ──► Node.js (Express, :3000) ──► PostgreSQL (:5432)
                                       ├─ POST /analizar-audio   (audio en memoria, no se guarda)
                                       ├─ /auth/*                (registro, login, perfil)
                                       └─ /historial/*           (análisis y ventiladores)
```

- Contraseñas de usuarios: cifradas con bcrypt. Sesión: token JWT (30 días).
- Cada usuario solo puede ver y borrar sus propios datos.
- Los audios nunca se escriben en disco: se procesan en RAM y se descartan.

## Base de datos

Las tablas se crean solas al iniciar el servidor (`api_local/bd/conexion.js`):

- `usuarios` (id, nombre, correo único, contrasena_hash, creado)
- `ventiladores` (usuario_id, ventilador_id, nombre, datos JSONB)
- `analisis` (usuario_id, fecha_iso, ventilador_id, estado, titulo, confianza, registro JSONB)

## Subir o actualizar el código

Desde PowerShell en la PC, carpeta `C:\Escritorio\YaMeroTruena`:

```powershell
ssh ymtadmin@yamerotruena.westus2.cloudapp.azure.com "mkdir -p ~/api"
scp -r api_local/analisis api_local/bd api_local/despliegue api_local/rutas api_local/senal api_local/utilidades api_local/wav api_local/config.js api_local/server.js api_local/web api_local/publico api_local/package.json api_local/package-lock.json ymtadmin@yamerotruena.westus2.cloudapp.azure.com:~/api/
```

En el servidor:

```bash
cd ~/api && bash despliegue/instalar.sh
```

La primera vez pide la contraseña de la base de datos y crea el `.env`.

## App web (para iPhone y computadoras)

Se publica en `https://yamerotruena.westus2.cloudapp.azure.com/app/` (la raíz `/` redirige ahí). La sirve el mismo Node (carpeta `api_local/web`, con compresión gzip). Para actualizarla, antes del `scp`:

```powershell
cd ya_mero_truena; flutter build web --release --base-href /app/ --pwa-strategy=none --output build/web_nube; cd ..
Remove-Item -Recurse -Force api_local/web; Copy-Item -Recurse ya_mero_truena/build/web_nube api_local/web
```

`--pwa-strategy=none` es importante: el service worker de Flutter intentaba precargar ~30 MB y la página se quedaba en blanco.
En iPhone: abrir el enlace en Safari › Compartir › **Agregar a pantalla de inicio**.

## HTTPS (solo la primera vez)

```bash
sudo certbot --nginx -d yamerotruena.westus2.cloudapp.azure.com
```

## Comandos útiles en el servidor

| Para | Comando |
|---|---|
| Ver si Node está corriendo | `pm2 status` |
| Ver los registros (logs) | `pm2 logs yamerotruena` |
| Reiniciar la API | `pm2 restart yamerotruena` |
| Ver usuarios registrados | `sudo -u postgres psql yamerotruena -c "SELECT id, nombre, correo, creado FROM usuarios;"` |
| Ver análisis guardados | `sudo -u postgres psql yamerotruena -c "SELECT usuario_id, fecha_iso, titulo, confianza FROM analisis ORDER BY fecha_iso DESC LIMIT 20;"` |
| Estado del firewall | `sudo ufw status` |

## Desarrollo local

```powershell
cd api_local; $env:PUERTO=3000; node server.js
```

Sin `DATABASE_URL` el servidor solo hace análisis (login e historial responden 503).
Para que la app use un servidor local (solo al compilar; el usuario no puede cambiarlo):
`flutter run --dart-define=SERVIDOR=http://192.168.x.x:3000`
