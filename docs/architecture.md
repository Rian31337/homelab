# Architecture

[← Back to README](../README.md)

## Hardware

One machine with a low-power desktop CPU.

| Part | Model | Used for |
|---|---|---|
| CPU | Intel Core i5-8500T, 6 cores | Everything; the UHD 630 iGPU handles video |
| RAM | 64 GB | |
| NVMe | 480 GB | Proxmox and the system disks of all guests (LVM-thin) |
| HDD | 3 × 3 TB | ZFS pool `tank`: photos, media, backups |
| SSD | 240 GB + 256 GB | ZFS pool `fast`: Immich database, scratch space |
| HDD | 1 TB surveillance disk | ZFS pool `nvr`: camera recordings |
| SATA card | ASMedia ASM1166 | Extra SATA ports |

More about the pools: [Storage and backups](storage-and-backups.md).

## Guests

| ID | Guest | Type | Cores / RAM | Role |
|---|---|---|---|---|
| 100 | `pi-hole` | LXC | 1 / 512 MB | DNS and ad blocking |
| 101 | `Jenkins` | VM | 1 / 2 GB | Deployments |
| 102 | `InfMon` | VM | 1 / 4 GB | Caddy, SSO, monitoring ("infra VM") |
| 103 | `Applications` | VM | 2 / 8 GB | Most apps ("apps VM") |
| 104 | `haos` | VM | 2 / 4 GB | Home Assistant OS |
| 400 | `fileserver` | LXC | 2 / 1 GB | NAS: Samba and Cockpit |
| 401 | `immich` | LXC | 4 / 6 GB | Photos |
| 402 | `frigate` | LXC | 4 / 4 GB | Cameras |
| 403 | `tailscale` | LXC | 1 / 512 MB | Remote access |
| 404 | `jellyfin` | LXC | 4 / 4 GB | Movies and TV shows |

Their definitions are in [`proxmox/`](../proxmox/).

## Boot order

After a power cut everything comes back on its own. What others need starts first.

```mermaid
flowchart LR
    A["1 · Tailscale, Pi-hole<br/>remote access, DNS"] --> B["2 · NAS<br/>shares"]
    B --> C["3 · Infra VM<br/>Caddy, SSO"]
    C --> D["4 · Home Assistant"]
    D --> E["5 · Apps VM"]
    E --> F["6 · Immich, Frigate,<br/>Jellyfin"]
    F --> G["7 · Jenkins"]
```

## What depends on what

Arrows mean "needs".

```mermaid
flowchart TB
    APPS[Apps with SSO] --> AUTH[Authelia]
    AUTH --> LDAP[LLDAP] & REDIS[Redis: sessions]
    WEB[Every https address] --> CADDY[Caddy] & DNS[Pi-hole DNS]
    IMMICH[Immich] --> TANK[("tank")] & FAST[("fast")]
    JELLY[Jellyfin] --> TANK
    FRIG[Frigate] --> NVR[("nvr")]
    DBB[Daily database backups] --> NAS[NAS] --> TANK
```

## Design decisions

**VMs for groups of apps, LXCs for special cases.** Most apps share one VM, which is simple to manage. Immich, Jellyfin and
Frigate are LXCs because they need direct access to ZFS datasets, and two of them to the GPU. Sharing these with a VM is harder.

**ZFS on the host, not in a NAS VM.** Datasets are bind-mounted into LXCs: no disk passthrough, no second file system and no
network file system between Immich and its photos.

**Jenkins on its own VM.** It deploys the infra VM, so it should not go down together with it, and restarting it cannot take down
Caddy or the monitoring.

**Home Assistant as a full VM.** Home Assistant OS supports only containers managed by its own Supervisor.

**Recordings on a separate disk.** Cameras write around the clock. Keeping them away from `tank` protects the photo disks from wear.
