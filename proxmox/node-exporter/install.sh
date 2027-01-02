#!/bin/bash
# Node Exporter + metryki ZFS/LVM/VM/kopii na hoscie Proxmox
# Uruchom jako root w tym katalogu: bash install.sh
# Metryki po instalacji: http://10.10.10.69:9100/metrics

set -euo pipefail
cd "$(dirname "$0")"

echo "==> prometheus-node-exporter (Debian)..."
# bez "recommends": pakiet z dodatkowymi kolektorami dublowalby Scrutiny (SMART)
DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends prometheus-node-exporter

echo "==> Skrypt i timer..."
install -m 0755 homelab-metrics.py /usr/local/sbin/homelab-metrics
install -m 0644 homelab-metrics.service homelab-metrics.timer /etc/systemd/system/
systemctl daemon-reload
systemctl enable --now prometheus-node-exporter homelab-metrics.timer
systemctl start homelab-metrics.service

echo "==> Sprawdzenie..."
sleep 2
curl -fsS http://localhost:9100/metrics | grep '^homelab_collector_success'
