#!/bin/sh
# Instalador del vigilante de Nextcloud en el NAS (ejecutar como root).
# Uso: sh instalar-watchdog.sh
# Requisito previo: tener nextcloud-watchdog.sh copiado en el home del usuario
#   (scp scripts/nextcloud-watchdog.sh pelotxo@NAS:~/nextcloud-watchdog.sh).
set -e

SRC=${1:-/var/services/homes/pelotxo/nextcloud-watchdog.sh}

cp "$SRC" /usr/local/bin/nextcloud-watchdog.sh
chmod 755 /usr/local/bin/nextcloud-watchdog.sh
chown root:root /usr/local/bin/nextcloud-watchdog.sh
sh -n /usr/local/bin/nextcloud-watchdog.sh

cp /etc/crontab /etc/crontab.bak-watchdog
grep -q nextcloud-watchdog /etc/crontab || \
  echo "*/5 * * * * root /usr/local/bin/nextcloud-watchdog.sh >/dev/null 2>&1" >> /etc/crontab

echo "Vigilante instalado. Línea de crontab añadida:"
tail -3 /etc/crontab

# Prueba en seco (no debe reiniciar nada si el contenedor está healthy/starting).
/usr/local/bin/nextcloud-watchdog.sh && echo "PRUEBA_WATCHDOG_OK"
