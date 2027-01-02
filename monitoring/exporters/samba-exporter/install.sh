#!/usr/bin/env bash
# Instalacja samba_exporter natywnie w kontenerze NAS (LXC 400 "fileserver",
# 10.10.10.71, Debian 13). Samba dziala tam natywnie (systemd smbd), wiec
# samba_statusd wola zwykly `smbstatus` - bez wrapperow.
#
# Uruchomienie (z hosta Proxmox):
#   pct push 400 install.sh /root/install.sh && pct push 400 samba_exporter.env /root/samba_exporter.env
#   pct exec 400 -- bash /root/install.sh
#
# Metryki po instalacji: http://10.10.10.71:9922/metrics

set -euo pipefail

SAMBA_EXPORTER_VERSION="1.41.6"
DEBIAN_VERSION="13"
DEB_FILE="samba-exporter_${SAMBA_EXPORTER_VERSION}.ppa1.debian${DEBIAN_VERSION}_amd64.deb"
DEB_URL="https://github.com/imker25/samba_exporter/releases/download/${SAMBA_EXPORTER_VERSION}/${DEB_FILE}"

log() { printf '\033[1;34m[samba_exporter]\033[0m %s\n' "$*"; }

[ "$(id -u)" -eq 0 ] || { echo "Uruchom jako root" >&2; exit 1; }

log "Pobieranie ${DEB_FILE}..."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
wget -q -O "$tmp/$DEB_FILE" "$DEB_URL"

log "Instalowanie pakietu..."
DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "$tmp/$DEB_FILE"

log "Konfigurowanie samba_exporter (nasluch 0.0.0.0:9922)..."
install -m 0644 "$(dirname "$0")/samba_exporter.env" /etc/default/samba_exporter

systemctl enable samba_statusd samba_exporter
systemctl restart samba_statusd samba_exporter
sleep 3

if curl -fsS "http://localhost:9922/metrics" >/dev/null 2>&1 || wget -qO- "http://localhost:9922/metrics" >/dev/null 2>&1; then
  log "OK - metryki dostepne na http://localhost:9922/metrics"
else
  echo "Metryki niedostepne - sprawdz: journalctl -u samba_statusd -u samba_exporter -n 50" >&2
  exit 1
fi
