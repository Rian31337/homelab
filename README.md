# Homelab

One small server at home running over 25 self-hosted services: photos, media, passwords, cameras, home automation and more.
Everything sits behind single sign-on, is monitored and backed up, and the services are deployed from Git.

> [!NOTE]
> This is a **sanitized mirror** of a private repository, updated automatically after every merge.
> IP addresses, domains, user names and hardware identifiers are replaced with examples, and no secrets are included.
> Take whatever is useful, but adapt it first: it will not run as is.

## At a glance

```mermaid
flowchart TB
    U([Browser or phone<br/>at home or over Tailscale])
    U -->|1 · find the address| D
    U -->|2 · HTTPS| C

    subgraph PVE["Proxmox VE · one physical host"]
        D[Pi-hole LXC<br/>DNS]
        subgraph INFRA["Infra VM"]
            C[Caddy<br/>reverse proxy] <-->|3 · who is it?| A[Authelia + LLDAP<br/>sign-in, users, groups]
            M[Prometheus, Grafana, Karma<br/>watch everything here]
        end
        C -->|4 · open the service| APPS & MEDIA & REST
        subgraph APPS["Apps VM"]
            S[Vaultwarden, 2FAuth,<br/>Ghostfolio, TREK and more]
        end
        subgraph MEDIA["Media LXCs"]
            I[Immich, Jellyfin,<br/>Frigate]
        end
        subgraph REST["Other guests"]
            H[Home Assistant,<br/>Jenkins]
            N[NAS]
        end
        MEDIA & N --> Z[("ZFS pools<br/>tank · fast · nvr")]
    end
```

| | |
|---|---|
| **Host** | Intel Core i5-8500T (6 cores), 64 GB RAM, NVMe for VM disks, 6 SATA disks for data |
| **Guests** | 4 VMs and 6 LXC containers, started in a fixed order |
| **Access** | Home network or Tailscale only |
| **Backups** | Local, offline USB and encrypted offsite copies |

## Documentation

| Page | What you will find |
|---|---|
| [Architecture](docs/architecture.md) | Hardware, guests, boot order, and why it is built this way |
| [Services](docs/services.md) | Every published service: what it does and where it runs |
| [Network](docs/network.md) | VLANs, DNS, certificates, remote access |
| [Access and SSO](docs/access.md) | Single sign-on, groups, granting and revoking access |
| [Storage and backups](docs/storage-and-backups.md) | ZFS pools and backup layers |
| [Monitoring](docs/monitoring.md) | Metrics, alert rules, notifications, dashboards |
| [Deployment](docs/deployment.md) | The Jenkins pipeline, secrets, adding a new service |
| [Recovery](docs/recovery.md) | What to do when something breaks, from one file to the whole server |

## Highlights

- **Access by group.** Each app has an LLDAP group and access is denied by default. Removing someone from a group also closes
  their sessions and accounts inside the apps ([lldap-access-sync](https://github.com/Rian31337/lldap-access-sync)).
- **Real certificates without exposure.** Let's Encrypt over DNS-01, so nothing has to be reachable from the internet.
- **Alerts on missing backups, not only failed ones.** A job that never started is noticed too.
- **Monitoring that is itself watched.** A separate VM reports when Prometheus goes silent.
- **Secrets encrypted in Git.** Config files hold only `__VAULT_name__` placeholders, filled in at deploy time.
- **One GPU, two containers.** The Intel iGPU does video transcoding in Jellyfin and object detection in Frigate, both unprivileged.

## Where to look in the code

| Path | What is there |
|---|---|
| [`infrastructure/caddy/Caddyfile`](infrastructure/caddy/Caddyfile) | Reverse proxy, TLS and SSO integration |
| [`infrastructure/authelia/configuration.yml`](infrastructure/authelia/configuration.yml) | Access rules and OIDC clients |
| [`infrastructure/jenkins/Jenkinsfile.remote`](infrastructure/jenkins/Jenkinsfile.remote) | Deployment pipeline |
| [`scripts/render_secrets.py`](scripts/render_secrets.py) | Filling in secrets from Ansible Vault |
| [`monitoring/prometheus/rules/homelab.yml`](monitoring/prometheus/rules/homelab.yml) | All alert rules |
| [`proxmox/node-exporter/homelab-metrics.py`](proxmox/node-exporter/homelab-metrics.py) | ZFS, LVM, guest and backup metrics from the Proxmox host |
| [`home/vaultwarden-backup/backup.sh`](home/vaultwarden-backup/backup.sh) | Encrypted, verified backup |
| [`proxmox/`](proxmox/) | VM and container definitions, boot order, backup job |

Code comments and alert texts are partly in Polish.

## How this mirror stays safe

```mermaid
flowchart LR
    A[Merge in private repo] --> B[Copy allowed files only] --> C[Replace private data]
    C --> D{Custom checks<br/>+ gitleaks}
    D -- clean --> E[Publish here]
    D -- anything suspicious --> F[Stop, publish nothing]
```

The same checks run on every pull request in the private repository, before anything is merged.

## Related projects

Tools I wrote for this homelab and published separately:

| Project | What it does |
|---|---|
| [lldap-access-sync](https://github.com/Rian31337/lldap-access-sync) | Revokes accounts and sessions inside apps when someone loses access |
| [zfs-usb-backup](https://github.com/Rian31337/zfs-usb-backup) | Plug in a USB disk, get an encrypted ZFS copy |
| [ghostfolio-importer-pl](https://github.com/Rian31337/ghostfolio-importer-pl) | Imports XTB and Polish treasury bonds into Ghostfolio |
| [dvd-auto-rip](https://github.com/Rian31337/dvd-auto-rip) | Insert a DVD, get a file |
| [ha-arrival-sms](https://github.com/Rian31337/ha-arrival-sms) | Home Assistant arrival messages |
| [cda-downloader](https://github.com/Rian31337/cda-downloader) | Small web page for saving videos to the media library |

## License

[MIT](LICENSE): use whatever is helpful. Third-party software keeps its own license.
