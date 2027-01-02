# Services

[← Back to README](../README.md)

## Home

| Service | What it is for | Runs on | Config |
|---|---|---|---|
| **Immich** | Photo and video library with phone backup | LXC 401 | [compose](../home/immich/docker-compose.yaml) |
| **Jellyfin** | Movies, TV shows and digitized tapes | LXC 404 | [compose](../home/jellyfin/docker-compose.yaml) |
| **Frigate** | Camera recording with object detection | LXC 402 | [compose](../home/frigate/docker-compose.yaml), [config](../home/frigate/config.yml) |
| **Home Assistant** | Home automation, also sends alert notifications | VM 104 | – |
| **Vaultwarden** | Passwords (Bitwarden apps) | Apps VM | [compose](../home/vaultwarden/docker-compose.yaml) |
| **2FAuth** | One-time codes | Apps VM | [compose](../home/2fauth/docker-compose.yaml) |
| **Ghostfolio** | Investment portfolio | Apps VM | [compose](../home/ghostfolio/docker-compose.yaml) |
| **Obligacje** | Values Polish treasury bonds for Ghostfolio | Apps VM | [compose](../home/obligacje/docker-compose.yaml) |
| **TREK** | Travel planner | Apps VM | [compose](../home/trek/docker-compose.yaml) |
| **Stirling PDF** | Merge, sign, convert and OCR PDFs | Apps VM | [compose](../home/stirling-pdf/docker-compose.yaml) |
| **Mini QR** | QR code generator | Apps VM | [compose](../home/mini-qr/docker-compose.yaml) |
| **CDA Downloader** | Saves videos to the media library | Apps VM | [separate project](https://github.com/Rian31337/cda-downloader) |
| **Asterisk** | Connects a phone number to an AI voice agent | Apps VM | [compose](../home/asterisk/docker-compose.yaml) |

## Infrastructure

| Service | What it is for | Runs on | Config |
|---|---|---|---|
| **Caddy** | HTTPS and reverse proxy for everything | Infra VM | [Caddyfile](../infrastructure/caddy/Caddyfile) |
| **Authelia** | Single sign-on, passkeys, 2FA | Infra VM | [configuration](../infrastructure/authelia/configuration.yml) |
| **LLDAP** | Users and groups | Infra VM | [compose](../infrastructure/lldap/docker-compose.yaml) |
| **Homepage** | Start page with all services | Infra VM | [config](../infrastructure/homepage/config/services.yaml) |
| **Portainer** | Container management | Infra VM | [compose](../infrastructure/portainer/docker-compose.yaml) |
| **Jenkins** | Deployments | VM 101 | [pipeline](../infrastructure/jenkins/Jenkinsfile.remote) |
| **Proxmox VE** | Hypervisor | Host | [guests](../proxmox/) |
| **NAS** | Samba shares, managed in Cockpit | LXC 400 | – |
| **Pi-hole** | DNS and ad blocking | LXC 100 | – |
| **Tailscale** | Remote access | LXC 403 | – |

## Monitoring

| Service | What it is for | Runs on | Config |
|---|---|---|---|
| **Grafana** | Dashboards | Infra VM | [compose](../monitoring/grafana/docker-compose.yaml) |
| **Prometheus** | Metrics and alert rules | Infra VM | [config](../monitoring/prometheus/prometheus.yml) |
| **Alertmanager** | Groups and routes alerts | Infra VM | [compose](../monitoring/alertmanager/docker-compose.yaml) |
| **Karma** | Active alerts and silences | Infra VM | [config](../monitoring/karma/karma.yaml) |
| **Scrutiny** | Disk health (SMART) | Infra VM | [compose](../monitoring/scrutiny/docker-compose.yaml) |
| **MySpeed** | Internet speed history | Infra VM | [compose](../infrastructure/myspeed/docker-compose.yaml) |

## Background helpers

| Container | Job |
|---|---|
| `access-sync` | Every 2 minutes: revokes access inside apps ([separate project](https://github.com/Rian31337/lldap-access-sync)) |
| `auth-backup`, `vaultwarden-backup`, `2fauth-backup` | Daily database backups to the NAS |
| `node-exporter`, `cadvisor`, `blackbox-exporter`, `unpoller`, `scrutiny-exporter` | Metrics for Prometheus |
| `glances`, `portainer-agent` | Data for Homepage and Portainer |
