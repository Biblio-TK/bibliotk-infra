# Guía de Configuración HTTPS/SSL (TLS 1.2/1.3) - Biblio-TK

Para cumplir con el **Riesgo #12** (*cifrado en tránsito*), habilitar el registro del **Service Worker (PWA)** y permitir el acceso a la **cámara del escáner QR (`getUserMedia`)** en dispositivos móviles fuera de `localhost`, [`nginx/prod.conf`](prod.conf) opera en el puerto `443` con **TLS 1.2 / TLS 1.3** y redirige todo el tráfico HTTP (`80`) a HTTPS (`301`).

> Nginx espera encontrar `fullchain.pem` y `privkey.pem` dentro del directorio montado en `/etc/nginx/certs` (configurable vía `SSL_CERTS_DIR` en `.env`, por defecto `./nginx/certs`).

---

## Opción A: Producción en Nube con Certbot / Let's Encrypt

1. Configura un registro DNS (`A`/`AAAA`) apuntando al servidor (ejemplo: `bibliotk.tudominio.edu.mx`).
2. Asegúrate de tener abiertos los puertos `80/tcp` y `443/tcp`.
3. Emite el certificado usando validación **HTTP-01** sobre `./nginx/certbot` (o modo `--standalone` antes de levantar Nginx):
   ```bash
   # Antes de levantar Nginx por primera vez (modo standalone):
   sudo certbot certonly --standalone \
     -d bibliotk.tudominio.edu.mx \
     --agree-tos -m admin@tudominio.edu.mx --non-interactive
   ```
   O, si Nginx ya está arriba sirviendo el puerto 80 (`/.well-known/acme-challenge/`):
   ```bash
   sudo certbot certonly --webroot \
     -w /ruta/a/bibliotk-infra/nginx/certbot \
     -d bibliotk.tudominio.edu.mx \
     --agree-tos -m admin@tudominio.edu.mx --non-interactive
   ```
4. Copia los archivos reales (desreferenciando los symlinks con `-L` para evitar errores dentro del contenedor Nginx) hacia `./nginx/certs/`:
   ```bash
   sudo cp -L /etc/letsencrypt/live/bibliotk.tudominio.edu.mx/fullchain.pem ./nginx/certs/fullchain.pem
   sudo cp -L /etc/letsencrypt/live/bibliotk.tudominio.edu.mx/privkey.pem ./nginx/certs/privkey.pem
   sudo chown "$USER:$USER" ./nginx/certs/*.pem && chmod 600 ./nginx/certs/privkey.pem
   ```
   Y asegúrate de tener en `.env.prod`:
   ```env
   SSL_CERTS_DIR=./nginx/certs
   ```
5. Levanta el stack de producción:
   ```bash
   make up-prod
   ```
6. Configura un hook de renovación automática en Certbot para copiar los nuevos certificados y recargar Nginx:
   ```bash
   sudo certbot renew --deploy-hook "cp -L /etc/letsencrypt/live/bibliotk.tudominio.edu.mx/fullchain.pem /ruta/a/bibliotk-infra/nginx/certs/fullchain.pem && cp -L /etc/letsencrypt/live/bibliotk.tudominio.edu.mx/privkey.pem /ruta/a/bibliotk-infra/nginx/certs/privkey.pem && chmod 600 /ruta/a/bibliotk-infra/nginx/certs/privkey.pem && docker exec bibliotk-nginx-prod nginx -s reload"
   ```

---

## Opción B: Servidor Local / LAN / Rocky Linux con CA Local Autofirmada

En redes escolares o servidores internos (ej. **Rocky Linux** en LAN sin dominio público), los navegadores móviles bloquean la cámara y la PWA si el certificado es autofirmado sin CA de confianza. El script [`scripts/generate-ssl-certs.sh`](../scripts/generate-ssl-certs.sh) genera una **CA local propia** (`bibliotk-local-ca.crt`) y firma un certificado con extensiones **SAN** (`DNS` + `IP`).

### 1. Generar la CA local y el certificado del servidor
```bash
# Reemplaza con el hostname interno y la IP LAN de tu servidor
./scripts/generate-ssl-certs.sh bibliotk.local 192.168.1.50
```
Esto crea en `nginx/certs/` (ignorado por Git):
- `fullchain.pem`: certificado del servidor + CA local.
- `privkey.pem`: llave privada (`chmod 600`).
- `bibliotk-local-ca.crt`: certificado público de la CA raíz local.

Asegúrate de que en `.env` esté configurado:
```env
SSL_CERTS_DIR=./nginx/certs
```
Y levanta producción con `make up-prod`.

### 2. Instalar la CA local en Rocky Linux (servidor y estaciones Linux)
```bash
sudo cp nginx/certs/bibliotk-local-ca.crt /etc/pki/ca-trust/source/anchors/
sudo update-ca-trust extract
```
*(En Debian/Ubuntu: copiar a `/usr/local/share/ca-certificates/bibliotk-local-ca.crt` y ejecutar `sudo update-ca-certificates`.)*

### 3. Instalar la CA local en dispositivos móviles (Android / iOS) para PWA y Cámara
- **Android:** transfiere `bibliotk-local-ca.crt` al teléfono e instálalo desde **Ajustes → Seguridad → Cifrado y credenciales → Instalar un certificado → Certificado de CA**.
- **iOS / iPadOS:** instala el perfil desde `bibliotk-local-ca.crt`, luego activa la confianza total en **Ajustes → General → Información → Ajustes de confianza de certificados**.

Con la CA instalada, el navegador reconocerá `https://192.168.1.50` o `https://bibliotk.local` como contexto seguro, habilitando `navigator.mediaDevices.getUserMedia` (escáner QR) y el Service Worker PWA (`ngsw.json`).
