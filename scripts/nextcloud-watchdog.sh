#!/bin/sh
# Vigilante del contenedor Nextcloud (NAS Synology, como root).
#
# Problema que resuelve: si mod_php se cuelga (p. ej. por el fallo conocido de
# segfault en aarch64 o por saturación de workers con peticiones a OnlyOffice),
# Apache deja de servir pero el contenedor sigue "Up": Docker NO reinicia
# contenedores por healthcheck (restart=unless-stopped solo actúa si el proceso
# muere). Resultado: nube.corrientelebeche.es caída hasta reinicio manual
# (incidencia 03-12-2026: 9 días unhealthy).
#
# Instalación en el NAS:
#   sudo cp nextcloud-watchdog.sh /usr/local/bin/ && sudo chmod +x /usr/local/bin/nextcloud-watchdog.sh
#   # Programar cada 5 minutos (root): ver sección "Programador" en GUIA_DESPLIEGUE.md
#   # o añadir a /etc/crontab:  */5 * * * * root /usr/local/bin/nextcloud-watchdog.sh

set -u
[ -x /usr/local/bin/fix-reverse-proxy-ws.py ] && /usr/bin/python3 /usr/local/bin/fix-reverse-proxy-ws.py >> /var/log/nextcloud-watchdog.log 2>&1
DOCKER=/usr/local/bin/docker
CONT=nextcloud
LOG=/var/log/nextcloud-watchdog.log

if ! "$DOCKER" inspect "$CONT" >/dev/null 2>&1; then
  exit 0
fi

ST=$("$DOCKER" inspect --format '{{.State.Health.Status}}' "$CONT" 2>/dev/null)

# "healthy" o "starting" (primeros 5 min tras arrancar) no requieren acción.
if [ "$ST" = "healthy" ] || [ "$ST" = "starting" ]; then
  exit 0
fi

# unhealthy (o sin healthcheck): comprobación doble con status.php real.
CODE=$("$DOCKER" exec "$CONT" curl -s -m 25 -o /dev/null -w '%{http_code}' http://localhost/status.php 2>/dev/null)

if [ "$CODE" != "200" ]; then
  echo "$(date -Is) estado=$ST status.php=$CODE -> reiniciando $CONT" >> "$LOG"
  "$DOCKER" restart "$CONT"
fi
