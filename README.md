# Homelab

Configuration of my home server: over 25 self-hosted services on Proxmox, with single sign-on, monitoring, backups and deployment from Git with Jenkins.

> [!NOTE]
> This is a **sanitized mirror** of a private repository, updated automatically after every merge.
> IP addresses, domains, user names and hardware identifiers are replaced with examples, and no secrets are included.
> It is meant to be read, not deployed as is.

## Architecture

```mermaid
flowchart TB
    U[Browser / phone] -->|LAN or Tailscale| C

    subgraph PVE[Proxmox VE]
        subgraph INFRA[Infra VM]
            C[Caddy<br/>TLS, reverse proxy] --> A[Authelia<br/>SSO + 2FA]
            A --> L[LLDAP<br/>users and groups]
            P[Prometheus] --> G[Grafana]
        end
        subgraph APPS[Apps VM]
            S[Vaultwarden, 2FAuth, Ghostfolio,<br/>Stirling PDF, Trek and more]
        end
        subgraph LXC[LXC containers]
            I[Immich, Jellyfin, Frigate]
            N[NAS on ZFS]
            D[Pi-hole DNS, Tailscale]
        end
        J[Jenkins VM]
        H[Home Assistant OS]
    end

    C --> S & I & N & H & J
    P -.metrics.-> S & N & H & J
    S & I --> N
```

## Highlights

| Area | How it works |
|---|---|
| **Access** | Services are not exposed to the internet: LAN or Tailscale only. Real Let's Encrypt certificates through DNS-01. |
| **Single sign-on** | Authelia with OIDC and forward-auth, passkeys and TOTP. Access is granted per app through LLDAP groups, and denied by default. |
| **Offboarding** | [lldap-access-sync](https://github.com/Rian31337/lldap-access-sync) also revokes accounts and sessions inside the apps. |
| **Deployment** | A Jenkins pipeline, started with one click after a merge, detects changed folders and deploys only those services over SSH. |
| **Secrets** | Encrypted with Ansible Vault. Git holds only `__VAULT_name__` placeholders, filled in at deploy time. Some services use `.env` files kept only on the server. |
| **Monitoring** | Prometheus and Grafana: hosts, containers, disk health, network, file shares and availability checks. |
| **Backups** | Daily database backups with integrity checks, weekly VM backups, ZFS snapshots, and [encrypted offline USB copies](https://github.com/Rian31337/zfs-usb-backup). |
| **Hardware use** | Intel iGPU passed through to unprivileged containers for video transcoding and object detection. |

## Where to look

| Path | What is there |
|---|---|
| [`infrastructure/authelia/configuration.yml`](infrastructure/authelia/configuration.yml) | Access rules and OIDC clients |
| [`infrastructure/caddy/Caddyfile`](infrastructure/caddy/Caddyfile) | Reverse proxy, TLS and SSO integration |
| [`infrastructure/jenkins/Jenkinsfile.remote`](infrastructure/jenkins/Jenkinsfile.remote) | Deployment pipeline |
| [`scripts/render_secrets.py`](scripts/render_secrets.py) | Filling in secrets from Ansible Vault |
| [`monitoring/prometheus/prometheus.yml`](monitoring/prometheus/prometheus.yml) | Metrics and availability checks |
| [`home/vaultwarden-backup/backup.sh`](home/vaultwarden-backup/backup.sh) | Encrypted, verified backup |
| [`proxmox/`](proxmox/) | VM and container definitions, boot order, backup jobs |

## How this mirror stays safe

```mermaid
flowchart LR
    A[Merge in private repo] --> B[Copy allowed files only] --> C[Replace private data]
    C --> D{Custom checks + gitleaks}
    D -- clean --> E[Publish here]
    D -- anything suspicious --> F[Stop, publish nothing]
```

The same checks run on every pull request in the private repository, before anything is merged.

## Related projects

Tools I wrote for this homelab and published separately:
[ghostfolio-xtb-importer](https://github.com/Rian31337/ghostfolio-xtb-importer) ·
[zfs-usb-backup](https://github.com/Rian31337/zfs-usb-backup) ·
[dvd-auto-rip](https://github.com/Rian31337/dvd-auto-rip) ·
[lldap-access-sync](https://github.com/Rian31337/lldap-access-sync) ·
[ha-arrival-sms](https://github.com/Rian31337/ha-arrival-sms) ·
[cda-downloader](https://github.com/Rian31337/cda-downloader)

## Known gaps

- Many images use `latest` instead of pinned versions, and there are no automated tests of the configuration itself.
- Everything runs on a single physical host, so there is no high availability.
- Some parts are set up by hand and only documented, for example the NAS and Pi-hole.
- Comments are partly in Polish.
