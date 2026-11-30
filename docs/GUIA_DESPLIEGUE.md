# Guía de despliegue — Nextcloud Lebeche (NAS Synology DS223)

> Desplegado: 2026-11-10 · NAS `192.168.50.94` (2,5 GbE USB) · Puerto público 443 (proxy inverso DSM)

## 1. Arquitectura

```text
https://nube.corrientelebeche.es
   → Cloudflare (Proxied, SSL Full strict) → router 443 → NAS
   → DSM Reverse Proxy → localhost:8087 → contenedor nextcloud:35.0-apache
        datos: /volume1/nextcloud  (bind mount)
        BD:    MariaDB 10 del NAS, 127.0.0.1:3307, base `nextcloud`
```

> ❌ **Nextcloud Office (Collabora) RETIRADO el 10-11-2026** (contenedor, imagen,
> apps `richdocuments`/`office` y proxy `office.corrientelebeche.es` eliminados):
> no iba bien en este NAS de 2 GB. Los ajustes para reintentarlo están en el
> histórico de git de este repo.

## 2. Base de datos (MariaDB 10 del NAS)

- BD `nextcloud` (utf8mb4) y usuario `nextcloud` con `ALL` sobre `nextcloud.*`.
- Ajustes aplicados el 2026-11-10 (backups `*.bak-20261110`):
  - `/var/packages/MariaDB10/etc/my.cnf`: `innodb_buffer_pool_size = 128M`,
    `max_allowed_packet = 64M`, `transaction_isolation = READ-COMMITTED`
    (en runtime se ve como `tx_isolation`).
  - `/var/packages/MariaDB10/etc/synology.cnf`: `innodb_buffer_pool_size=128M`
    (este fichero se carga después y pisaba el ajuste; OJO tras actualizar MariaDB10).
- ⚠️ Tras cada update del paquete MariaDB10, recomprobar
  `SHOW VARIABLES LIKE '%isolation%'; SELECT @@innodb_buffer_pool_size;`

## 3. Proyecto Docker

- NAS: `/volume1/stacks/nextcloud/` (`compose.yaml`, `apache-mpm.conf`, `.env` chmod 600).
- Repo local: `G:\GITHUB\lebeche-nextcloud\docker\`.
- Comandos:

```bash
cd /volume1/stacks/nextcloud
sudo docker compose up -d
sudo docker compose pull && sudo docker compose up -d   # actualizar
sudo docker logs -f nextcloud
sudo docker exec -u www-data nextcloud php occ status
```

- Límites de RAM (NAS de 2 GB): Apache prefork 2/1/3/8 (`apache-mpm.conf`);
  Nextcloud `mem_limit 900m`.
- **JIT de OPcache desactivado (10-11-2026):** montado `php-nas.ini` como
  `/usr/local/etc/php/conf.d/zz-nas.ini` (SIGSEGV de mod_php con PHP 8.5 tras
  cambios de apps). No reactivar.
  ⚠️ **19-11-2026:** al añadir Redis al compose del NAS se perdió este montaje y la
  nube volvió a caer (54× `AH00051` al actualizar Calendar 6.7.0 desde la web).
  **Si se regenera/edita el compose, verificar que `zz-nas.ini` sigue montado**
  (`docker exec nextcloud php -i | grep opcache.jit` → `off`).
- **Imagen pineada a `nextcloud:35.0.3-apache`** (19-11-2026): evita pulls
  silenciosos de la rama móvil `35.0`.
- **Healthcheck** en el compose (`curl http://localhost/status.php` cada 2 min):
  si mod_php vuelve a colgarse, Docker reinicia el contenedor automáticamente.
- **Office retirado (10-11-2026):** el servicio `collabora` ya no está en el compose.

## 4. Proxy inverso (DSM)

Panel de control → Portal de inicio de sesión → Avanzado → Proxy inverso:

| Origen | Destino |
|---|---|
| `nube.corrientelebeche.es` : 443 (HTTPS) | `localhost:8087` (HTTP) |

~~`office.corrientelebeche.es` → `localhost:9980`~~ (eliminada 10-11-2026).

- Certificado: **Cloudflare Origin `*.corrientelebeche.es`** (válido hasta 2041).
- La GUI de DSM 7.4 no expone selector de certificado por regla: el certificado se
  asigna copiando los `.pem` del cert de Cloudflare en
  `/usr/syno/etc/www/certificate/ReverseProxy_<uuid>/` y editando su `cert.conf`
  (ver plantilla de la entrada "Mail Hostalia"). Tras cambiarlo: `nginx -s reload`.

## 5. DNS (Cloudflare)

| Tipo | Nombre | Contenido | Proxy |
|---|---|---|---|
| CNAME | `nube` | `pelotxo.synology.me` | Proxied |
| CNAME | `office` | `pelotxo.synology.me` | ⚠️ retirado (borrable) |

- SSL/TLS: `Full (strict)`.
- Cache Rule: Bypass para `nube.corrientelebeche.es` (y `office` si vuelve).
- Límite de subida de Cloudflare Free: 100 MB por petición (Nextcloud usa chunking).

## 6. Configuración aplicada (`occ`)

trusted_proxies (127.0.0.1, 172.16.0.0/12, 192.168.50.0/24),
forwarded_for_headers HTTP_X_FORWARDED_FOR, overwriteprotocol https,
overwrite.cli.url https://nube.corrientelebeche.es, overwritehost nube.corrientelebeche.es,

## 7. Apps habilitadas (49)

Calendar, Contacts, Mail, Tasks, Forms, Polls, Photos, Activity, **Notes, Cospend, Bookmarks, Picker, Admin Cockpit, Tables** (19-11-2026) + núcleo (Files, DAV,
Sharing, Versiones, Papelera, Visor, 2FA, Texto...).

**Eliminadas (10-11-2026):** `richdocuments` (notes/bookmarks/spreed fueron
reinstaladas después; `deck` se instaló y eliminó de nuevo el 19-11-2026).
**Deshabilitadas:** `office`, `federation`, `recommendations`, `related_resources`,
`weather_status`, `user_status`, `support`, `survey_client`, `webhook_listeners`,
`contactsinteraction`, `files_external`, `admin_audit`, `encryption`, `serverinfo`,
`suspicious_login`, `systemtags`, `twofactor_nextcloud_notification`, `user_ldap`,
`nextcloud_announcements`, `files_downloadlimit`, `files_lock`, `files_reminders`.
No deshabilitables (núcleo NC 35): `federatedfilesharing`, `cloud_federation_api`,
`lookup_server_connector`, `profile`, `workflowengine`, `oauth2`, `twofactor_backupcodes`.

**Mail:** la cuenta `monderas@corrientelebeche.es` (Hostalia) ya está configurada
para el usuario `monderas` (`occ mail:account:create-imap`). Para más usuarios:
Ajustes → Correo → Añadir cuenta, o `occ mail:account:create-imap` con sus datos.

**No activar** (RAM 2 GB): Full Text Search, Recognize, Talk HPB, OnlyOffice (4 GB), ClamAV.

## 8. Calendario compartido

- Grupo `Monderas`; usuario `monderas` (password en CREDENCIALES).
- Calendarios `lebeche`, `actividades`, `asambleas` **compartidos con el grupo
  `Monderas` (lectura/escritura)** — se comparten por **POST** al calendario con XML
  `{http://owncloud.org/ns}share` (ver histórico de git / CONTEXT.md), no con PROPPATCH.
- CalDAV: `https://nube.corrientelebeche.es/remote.php/dav/`

## 9. Tareas programadas

Añadidas a `/etc/crontab` (el 2026-11-10):

| Horario | Comando |
|---|---|
| `*/5 * * * *` | `/var/services/homes/pelotxo/scripts/nextcloud-cron.sh` |
| `30 4 * * 0` | `/var/services/homes/pelotxo/scripts/backup-db.sh` |

⚠️ DSM puede regenerar `/etc/crontab` tras cambios de tareas/paquetes: si las líneas
desaparecen, recrearlas también desde Panel de control → Programador de tareas.

## 10. Backup y restauración

- Datos: `/volume1/nextcloud` → pendiente de añadir a HyperBackup hacia
  `/volume2/Backup_NAS` (la replicación Snapshot Replication quedó desactivada).
- BD: volcado semanal a `/volume2/Backup_NAS/nextcloud-db/` (retención 7).
- Restaurar BD: `gunzip < nextcloud-YYYYMMDD.sql.gz | mysql -u root -p nextcloud`.
- Restaurar datos: copiar la carpeta y `occ files:scan --all`.
- **Sin backup offsite**: recomendable USB externo o HyperBackup a la nube.

## 11. Actualizaciones

- Imagen pineada a `35.0.3-apache` (19-11-2026); para saltar de major, `occ upgrade`
  con la imagen nueva y verificar apps compatibles.
- ⚠️ **No actualizar apps desde la interfaz web** (`POST /ocs/.../apps/update` de la
  tienda): fue el disparador de los dos incidentes de segfault (10-11 y 19-11-2026).
  Actualizar por CLI: `docker exec -u www-data nextcloud php occ app:update --all`
  en una ventana tranquila y verificar luego `occ status` (maintenance false).
- Tras actualizar DSM: revisar proxy inverso (certificados de `ReverseProxy_*`),
  `eth1` (USB 2,5G) y `verificar-salud.sh`.

## 12. Solución de problemas

| Síntoma | Causa | Acción |
|---|---|---|
| `occ` no arranca | BD caída | `synopkg status MariaDB10`; ver `/var/packages/MariaDB10/target/mysql/Pelotxo-NAS.err` |
| 403/“untrusted domain” | dominio no en trusted_domains | `occ config:system:set trusted_domains N --value=...` |
| Aviso transaction isolation | se perdió el ajuste | recomprobar `SHOW VARIABLES LIKE '%isolation%'` |
| 413 al subir | límite Cloudflare 100 MB | usar cliente de escritorio (chunking) |
| 502 en `nube` + “Empty reply” en el puerto 8087 | segfault de mod_php (`AH00051`, JIT de OPcache activo) | `docker exec nextcloud php -i \| grep opcache.jit` → si no da `off`, recrear con el compose del repo (montaje `php-nas.ini`); si quedó `maintenance: true`, `occ maintenance:mode --off` |
| RAM al límite | picos de Apache | revisar `apache-mpm.conf` y `docker stats` |
| “Login is invalid because files already exist for this user” al recrear un usuario | datadir huérfano | mover `data/<usuario>` antes de `occ user:add` |

default_phone_region ES, maintenance_window_start 1, logtimezone Europe/Madrid,
memcache.local APCu, background:cron, previews 2048/50, default_quota 20GB,
SMTP Hostalia (smtp.dominioabsoluto.net:587 TLS, monderas@corrientelebeche.es).

## 13. Talk + TURN (coturn) — reuniones pequeñas

- Contenedor `coturn` en `/volume1/stacks/coturn/` (`compose.yaml` + `turnserver.conf`,
  chown nobody, `network_mode: host`): escucha 3478 TCP/UDP, relay 50000-50100 UDP,
  `relay-ip=192.168.50.94`, `external-ip=<IP pública>/192.168.50.94`, auth por
  **shared secret** (en `turnserver.conf`).
- Talk: `occ talk:turn:add turn pelotxo.synology.me:3478 udp,tcp --secret=<secret>`
  y `occ talk:stun:add pelotxo.synology.me:3478`.
- Router: reenviar **3478 TCP/UDP** y **50000–50100 UDP** → `192.168.50.94`.
  Si cambia la IP pública, actualizar `external-ip` y reiniciar el contenedor.
- Verificado 15-11-2026 contra la IP pública (TCP 3478 y UDP STUN responden).
- **Sin HPB**: vale para grupos pequeños (3-8 personas). Para congresos/grupos grandes,
  montar `nextcloud-spreed-signaling` (+ Redis) en un servidor auxiliar con más RAM.

## 14. Correo compartido de Hostalia (todas las cuentas)

- Crear buzón para una usuaria:
  `occ mail:account:create-imap <uid> "Correo Lebeche" monderas@corrientelebeche.es
  imap.dominioabsoluto.net 993 ssl monderas@corrientelebeche.es <pass> smtp.dominioabsoluto.net
  587 tls monderas@corrientelebeche.es <pass> password`
- Provisionamiento automático: `~/scripts/mail-provision.sh` (recorre el grupo `Monderas`
  y crea el buzón donde falte) + crontab diario 05:15. Las cuentas nuevas del grupo lo
  reciben automáticamente.
- ⚠️ **Carpetas predeterminadas (26-11-2026):** Hostalia no anuncia por IMAP las carpetas
  especiales `\Trash`/`\Junk`, así que Nextcloud Mail no asigna papelera y no deja borrar
  correos ("no se ha especificado una papelera de reciclaje"). Solución aplicada:
  `mail-provision.sh` asigna ahora por BD `trash_mailbox_id` → `Papelera` y
  `junk_mailbox_id` → `Correo no deseado` (y `sent`/`drafts` → `Sent`/`Drafts`) a todas
  las cuentas del grupo. Por UI también se puede hacer por cuenta: Ajustes de Correo →
  la cuenta → Carpetas predeterminadas.

## 15. Equipos (Teams) visibles con solicitud de admisión

- `occ circles:manage:config <circle_id> VISIBLE OPEN JOINREQUEST` — el equipo aparece a
  todas las usuarias y cualquiera puede solicitar unirse (confirmación de un moderador).
- Para desactivar un flag, prefijar con guion bajo (p. ej. `_OPEN`).
## 16. Redis (memcache: locking y caché distribuida)

- Servicio `redis` en el compose (`redis:7-alpine`, `--save "" --appendonly no`,
  `--maxmemory 128mb --maxmemory-policy allkeys-lru`, `mem_limit 128m`).
- Configuración:

```bash
occ config:system:set memcache.distributed --value='\OC\Memcache\Redis'
occ config:system:set memcache.locking --value='\OC\Memcache\Redis'
occ config:system:set redis host --value=nextcloud-redis
occ config:system:set redis port --type=integer --value=6379
# luego: docker compose restart nextcloud
```

- Verificar: `docker exec nextcloud-redis redis-cli ping` (PONG) y `dbsize` > 0.
- Nota 16-11-2026: HPB externo de Spreed Cloud eliminado (`talk:signaling:delete`);
  Talk usa solo el TURN propio (coturn).
## 17. Office (OnlyOffice) y Talk HPB en el PC auxiliar (16-11-2026)

- **OnlyOffice** corre en el PC auxiliar ZimaOS (`192.168.50.95:9980`, compose en
  `/tmp/lebeche/onlyoffice`, volumen nombrado `onlyoffice_data`, JWT habilitado).
  En el NAS:

```bash
occ app:install onlyoffice && occ app:enable onlyoffice
occ config:app:set onlyoffice DocumentServerUrl --value="https://office.corrientelebeche.es"
occ config:app:set onlyoffice jwt_secret --value=<JWT>   # mismo que el compose
occ onlyoffice:documentserver --check                    # debe decir "successfully connected"
```

- **Talk HPB** en el PC auxiliar (`192.168.50.95:8081`, imagen
  `strukturag/nextcloud-spreed-signaling`, backend `https://nube.corrientelebeche.es`,
  HASH_KEY/BLOCK_KEY/SHARED_SECRET persistentes por env). En el NAS:

```bash
occ talk:signaling:add https://signaling.corrientelebeche.es/ <SHARED_SECRET> --verify
occ talk:signaling:list
```

- **Proxy inverso DSM 7.4**: bloques `server{}` en el w3conf de
  `/usr/local/etc/nginx/sites-available/` (el JSON `ReverseProxy.json` solo no aplica).
  El nginx de DSM **elimina la cabecera `Upgrade` del cliente** → en `location /spreed`
  se fijan `proxy_set_header Upgrade "websocket"` y `Connection "Upgrade"`.
  HSTS `max-age=15552000` en `nube`, `office` y `signaling`. Certs de origen: los de
  `pelotxo.synology.me` (Cloudflare modo Full).
- **Nota importante (16-11-2026)**: `DocumentServerInternalUrl` **debe acabar en `/`**
  (`http://192.168.50.95:9980/`); sin barra, la app genera URLs rotas
  (`...:9980converter`) y fallan las miniaturas/conversiones.
- La app **oculta sus opciones de "Nuevo"** (Documento/Hoja/Presentación en el menú «+»
  de Archivos) cuando `config:app:get onlyoffice settingsError` no está vacío: basta con
  que el `onlyoffice:documentserver --check` falle una vez (p. ej., por un corte de DNS)
  para que desaparezcan. Si el check vuelve a pasar, el error se limpia solo.
## 18. Actualizaciones (Nextcloud, apps y PC auxiliar)

Cadencia recomendada: **1 vez al mes**, y nunca justo antes de un evento importante.

1. **Copia previa de la BD** (en el NAS):

   ```bash
   bash /volume1/stacks/nextcloud/scripts/backup-db.sh
   ```

   (además hay un backup semanal automático por cron).

2. **Actualizar Nextcloud (misma rama, p. ej. 35.x)**:

   ```bash
   cd /volume1/stacks/nextcloud && docker compose pull && docker compose up -d
   docker logs -f nextcloud   # el contenedor aplica `occ upgrade` solo al arrancar
   ```

3. **Tras cada actualización**:

   ```bash
   occ status
   occ db:add-missing-indices
   occ app:update --all
   # occ maintenance:repair --include-expensive  (solo si algo lo pide)
   ```

4. **Salto de rama (p. ej. 35 → 36)**: editar `image: nextcloud:36-apache` en
   `compose.yaml`, comprobar **antes** la compatibilidad de las apps instaladas
   (onlyoffice, mail, groupfolders, circles, polls…) y hacer backup de BD y, si se puede,
   del datadir. No saltar de rama sin probar en un entorno de pruebas.

5. **PC auxiliar** (OnlyOffice + HPB): por SSH en el PC:

   ```bash
   /mnt/overlay/lebeche-tools/lebeche-up.sh   # pull + up de los dos servicios
   ```

6. Usar solo el canal **estable** (las etiquetas `latest` y `35.0-apache` lo son).
---

## Anexo — Incidente 22-11-2026 (asamblea general): lecciones y blindaje

### a) Regla de oro: imagenes SIEMPRE fijadas (nunca `:latest`)
El 22-11 la asamblea estuvo a punto de quedarse sin TURN: `coturn/coturn:latest`
se habia actualizado sola a la 4.19.2 (regresion que cuelga el relay init y
retira opciones como `no-loopback-peers`). Desde entonces TODO va fijado:

| Servicio | Imagen fijada | Donde |
|---|---|---|
| Nextcloud | `nextcloud:35.0.3-apache` | `/volume1/stacks/nextcloud/compose.yaml` |
| coturn | `coturn/coturn:4.6.3` | `/volume1/stacks/coturn/compose.yaml` |
| HPB Talk | `strukturag/nextcloud-spreed-signaling@sha256:8eca17b1...` | PC `/mnt/overlay/lebeche-tools/compose/talk/compose.yaml` |
| OnlyOffice | `onlyoffice/documentserver@sha256:ca17889f...` (=10.0) | PC `/mnt/overlay/lebeche-tools/compose/onlyoffice/compose.yaml` |
| cloudflared | `cloudflare/cloudflared:2025.9.1` | contenedor `cf-quick` |

Para actualizar: elegir version explicita, probar y entonces cambiar el compose.
**Nunca** `docker compose pull` con `:latest` en produccion.

### b) coturn: rango relay reservado en el kernel
El rango 50000-50100 cae dentro del rango efimero del kernel (32768-60999) y
coturn se cuelga en «Wait for relay ports initialization». Reservarlo:
`sysctl -w net.ipv4.ip_local_reserved_ports=50000-50100` (persistir en una
tarea de arranque del DSM). Ademas `external-ip` debe reflejar la IP publica
vigente (cambia con el ISP): hoy `79.112.137.33/192.168.50.94`.

### c) OnlyOffice: descargas por LAN (StorageUrl)
El DocumentServer descargaba los documentos por la URL publica (Cloudflare) y
cada fallo/504 de CF aparecia «El servidor de OnlyOffice no esta disponible».
Configurado: `occ config:app:set onlyoffice StorageUrl --value=http://192.168.50.94:8087/`
(**con barra final**, si no la URL sale mal: `...:8087apps/...`). El DS ya no
depende de Cloudflare para abrir documentos.

### d) Signaling HPB: cabeceras WebSocket del w3conf
El update DSM 7.4.1 regenero el w3conf y perdio `Upgrade`/`Connection` en
`/spreed`. Restaurado con include persistente `/usr/local/etc/nginx/spreed_ws.conf`
(location /spreed -> HPB). **Tras cada update DSM: verificar que el include sigue
en el w3conf y que el WebSocket devuelve 101.**

### e) Monitor de salud horario (contenedor lebeche-cron del PC)
`/DATA/lebeche-cron/bin/salud.sh` (crontab `0 * * * *`): comprueba nube,
OnlyOffice, HPB, coturn y el certificado Cloudflare IPv4; envia email a
`monderas@` solo en cambios de estado; y **restaura automaticamente el HPB en
Talk** (`occ talk:signaling:add ... --verify`) cuando Cloudflare vuelve a servir
cert valido. Contrasena sudo del NAS en `/DATA/lebeche-cron/etc/nas.pass` (600).

### f) Incidente Cloudflare (cert IPv4 europeo)
Desde el 22-11-2026 ~15:00 UTC, Cloudflare sirve el certificado fallback
`CN=core1.netops.test` en los edges IPv4 europeos `188.114.96.0/23` para todos
los hostnames de la zona (nube, signaling, ...). IPv6 y las IPs clasicas
(104.21.25.251 / 172.67.134.244) sirven el certificado bueno (Google Trust
Services, `*.corrientelebeche.es`). Plan B operativo: tunel cloudflared
(`cf-quick` -> `https://agricultural-radios-salvador-microphone.trycloudflare.com`,
anadido a `trusted_domains`) y HPB desactivado en Talk (P2P+TURN). Cuando CF se
recupere: el monitor restaura el HPB solo y se puede retirar el tunel.

### g) Acceso IPv4 restaurado (22-11 noche): grey-cloud + Let's Encrypt
Cloudflare confirmo que no puede reasignar las IPs de la zona: el rango
188.114.96.0/20 esta bloqueado por los ISP espanoles (sentencia LaLiga /
Telefonica, Juzgado de lo Mercantil n. 6 de Barcelona, 18-12-2024). Solucion
adoptada:
1. **DNS only (gris)** en los registros de Cloudflare. Los CNAME siguen
   apuntando a `pelotxo.synology.me` (Synology DDNS actualiza la IP dinamica).
2. **Certificado Let's Encrypt desde DSM** (Seguridad -> Certificado -> Agregar):
   dominio `nube.corrientelebeche.es`, alias separados por `;` sin espacios
   (p. ej. `signaling.corrientelebeche.es`). Los certificados se guardan en
   `/usr/syno/etc/certificate/_archive/<id>/` (RSA/ECC + fullchain + privkey).
3. **Asignacion manual al Reverse Proxy**: cada bloque del w3conf incluye un
   `cert.conf` de un grupo `ReverseProxy_<uuid>`; se reescribe ese fichero con:
   `ssl_certificate ..._archive/<id>/ECC-fullchain.pem;` + `ssl_certificate_key`
   (ECC) y el par RSA. Despues `nginx -s reload`.
   NOTA: cualquier guardado posterior en la GUI del Reverse Proxy regenera los
   cert.conf y vuelve al certificado por defecto -> hay que reasignar.
4. El w3conf regenerado pierde el include `/usr/local/etc/nginx/spreed_ws.conf`
   (cabeceras WebSocket del signaling) -> re-anadirlo tras cada regeneracion.
5. Tras el cambio, el HPB volvio a validar el backend (el NAS sirve cert LE
   valido) y se restauro en Talk (`occ talk:signaling:add ... --verify`).

Segundo certificado (22-11 noche): dominio `office.corrientelebeche.es` + alias
`correo.corrientelebeche.es;jellyfin.corrientelebeche.es` (id _archive/s1Haql),
asignado a los grupos `ReverseProxy_ca52d6ee` (office) y `ReverseProxy_976d7512`
(jellyfin). OnlyOffice verificado abriendo un documento (editor 10.0 activo,
descarga del DocumentServer por LAN 200).

### h) Grabacion de llamadas (23-11-2026)
Servidor de grabacion oficial `nextcloud/nextcloud-talk-recording` construido en el
PC (imagen local `talk-recording:1.0.0`: ubuntu:20.04 + Firefox + geckodriver +
ffmpeg + Xvfb; sin Chromium). Compose: `/mnt/overlay/lebeche-tools/compose/recording/`
(puerto 1234, shm 2g, server.conf con secretos y resolucion 1280x720).
- El PC NO tiene `docker build` ni plugins cargados: usar
  `/usr/lib/docker/cli-plugins/docker-buildx` y `/usr/lib/docker/cli-plugins/docker-compose`
  con `DOCKER_CONFIG=/tmp/dockercfg`.
- HPB: env `INTERNAL_SHARED_SECRET_KEY` fijada (cliente interno del grabador).
- Talk: `occ config:app:set spreed recording_servers` con formato
  `{"secret":"X","servers":[{"server":"http://192.168.50.95:1234","secret":"X"}]}`;
  la clave que habilita la funcion es `call_recording` (por defecto `yes`).
- La API de llamadas exige sesion (cookies); con basic auth da 404.
- Las grabaciones se suben a `files/Talk/Recording/<token>/` del moderador.
- CPU (i3-3240T): evitar transcodificar en Jellyfin durante una grabacion.

### i) Monitor de salud v2 (cada 5 min)
`/DATA/lebeche-cron/bin/salud.sh`: comprueba contenedores del PC (socket docker
montado en lebeche-cron), nube LAN/WAN, HPB, OnlyOffice, recording (404=ok),
coturn, discos, certificados LE (s_client -checkend 15 dias) y backup BD (7 dias).
Auto-reparacion con cooldowns (docker start/restart; restart de nextcloud/coturn).
Un solo aviso por cambio de estado a `hola@diplotech.es` (SMTP
`smtp.buzondecorreo.com:465`, auth hola@diplotech.es).

Web (23-11): el sitio de WebStation (`www`/raiz) usaba el certificado de
pelotxo; emitido LE (`corrientelebeche.es` + alias `www`, _archive/CqwjKN) y
asignado al grupo `WebStation_cb8ecc8a` (mismo procedimiento de cert.conf que
en el apartado g.3).

### j) Subidas sin limite (24-11-2026)
Para subir archivos grandes por navegador hay QUE ajustar los dos limites:
- `PHP_UPLOAD_LIMIT: 0` y `APACHE_BODY_LIMIT: 0` en el compose (el de Apache
  vale 1 GB por defecto y es el que daba 413 «Request Entity Too Large»).
- En `php-nas.ini`: `upload_max_filesize=0`, `post_max_size=0` y
  `upload_tmp_dir=/var/www/html/data/tmp-upload` (directorio `tmp-upload` en
  `/volume1/nextcloud`, owner 33:33) para que el temporal de subidas viva en
  el volumen grande y no llene el overlay del contenedor.
- Verificado con una subida real de 2,6 GB (PUT 201). Las cuotas por carpeta
  (100 GB en groupfolders) y por usuario siguen aplicando.
