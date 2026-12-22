# Samba Exporter

Prometheus exporter dla metryk serwera Samba: https://github.com/imker25/samba_exporter

## Architektura

Samba dziala natywnie (systemd `smbd`) w kontenerze NAS — LXC 400 `fileserver`
(`10.10.10.71`, Debian 13) na Proxmoxie. `samba_exporter` to usluga **hostowa**
(pakiet DEB + systemd) zainstalowana w tym samym kontenerze i sklada sie z dwoch procesow:

- **samba_statusd** (root) - wola `smbstatus` i zbiera dane
- **samba_exporter** (uzytkownik `samba-exporter`) - eksponuje metryki na porcie `9922`

Wczesniej Samba dzialala w kontenerze Docker (`crazymax/samba`) na apps VM
(`10.10.10.21`) i wymagala wrappera `smbstatus` -> `docker exec`. Ta Samba zostala
wycofana (PR #174).

## Instalacja (jednorazowo, recznie)

Z hosta Proxmox (`10.10.10.69`):

```bash
cd monitoring/exporters/samba-exporter
pct push 400 install.sh /root/install.sh
pct push 400 samba_exporter.env /root/samba_exporter.env
pct exec 400 -- bash /root/install.sh
```

Skrypt:
1. Pobiera pakiet `samba-exporter` dla Debiana 13
2. Instaluje `samba_exporter` + `samba_statusd`
3. Konfiguruje nasluchiwanie na `0.0.0.0:9922`
4. Wlacza i uruchamia obie uslugi

## Weryfikacja

```bash
curl http://10.10.10.71:9922/metrics
pct exec 400 -- systemctl status samba_statusd samba_exporter
```

## Prometheus

Prometheus scrapuje metryki z `10.10.10.71:9922` (job `samba` w `monitoring/prometheus/prometheus.yml`).
Dostepnosc portu SMB sprawdza Blackbox (`blackbox-tcp`, `10.10.10.71:445`).

## Pliki

| Plik | Opis | Cel w kontenerze |
|------|------|------------------|
| `install.sh` | Skrypt instalacyjny | - |
| `samba_exporter.env` | Konfiguracja portu | `/etc/default/samba_exporter` |
