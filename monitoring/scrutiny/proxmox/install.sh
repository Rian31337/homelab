#!/bin/bash
# Instalacja Scrutiny Collector na Proxmoxie
# Uruchom jako root: bash install.sh

set -e

COLLECTOR_VERSION="v0.8.1"
HUB_URL="http://10.10.10.26:8080"

echo "==> Pobieranie scrutiny-collector ${COLLECTOR_VERSION}..."
curl -fsSL "https://github.com/AnalogJ/scrutiny/releases/download/${COLLECTOR_VERSION}/scrutiny-collector-metrics-linux-amd64" \
  -o /usr/local/bin/scrutiny-collector
chmod +x /usr/local/bin/scrutiny-collector

echo "==> Konfiguracja..."
mkdir -p /opt/scrutiny/config
cp collector.yaml /opt/scrutiny/config/collector.yaml

echo "==> Instalacja systemd units..."
cp scrutiny-collector.service /etc/systemd/system/
cp scrutiny-collector.timer /etc/systemd/system/

echo "==> Uruchomienie timera..."
systemctl daemon-reload
systemctl enable scrutiny-collector.timer
systemctl start scrutiny-collector.timer

echo "==> Gotowe! Collector odpala sie co 15 minut."
echo "    Hub: ${HUB_URL}"
systemctl status scrutiny-collector.timer --no-pager
