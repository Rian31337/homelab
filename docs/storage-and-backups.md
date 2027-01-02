# Storage and backups

[← Back to README](../README.md)

## ZFS pools

```mermaid
flowchart TB
    subgraph tank["tank · RAIDZ1 · about 5.3 TB usable"]
        T1[3 × 3 TB HDD<br/>survives one failed disk]
    end
    subgraph fast["fast · mirror · about 220 GB"]
        F1[2 × SSD<br/>survives one failed disk]
    end
    subgraph nvr["nvr · about 900 GB"]
        N1[1 TB HDD<br/>for continuous writing]
    end
    tank --> T2[Photos, media, backups, file shares]
    fast --> F2[Immich database, scratch space]
    nvr --> N2[Camera recordings]
```

- The pools live on the Proxmox host. LXCs get only the datasets they need, media mostly read-only.
- Large files use 1 MB records, the Immich database 16 KB.
- All pools are scrubbed monthly. Disk health is checked every 15 minutes by Scrutiny.
- System disks of VMs and LXCs are on a separate NVMe drive.

`fast` started as a stripe and was converted to a mirror online, without copying the data away: one disk was removed
(`zpool remove`, which moves its data to the other) and then attached back as a mirror (`zpool attach`).

## Backup layers

```mermaid
flowchart LR
    subgraph SRC[Live data]
        G[VMs and LXCs]
        DB[App databases]
        PH[Photos and archive]
    end
    subgraph L1["1 · Same server"]
        B[("Backup dataset<br/>on tank")]
        SN[("ZFS snapshots")]
    end
    subgraph L2["2 · Offline"]
        USB1[USB disk:<br/>guest and database backups]
        USB2[USB disk:<br/>photos and archive]
    end
    subgraph L3["3 · Offsite"]
        S3[("S3 Glacier<br/>Deep Archive")]
    end
    G -->|weekly| B
    DB -->|daily| B
    PH -->|daily| SN
    B -->|when plugged in| USB1
    SN -->|when plugged in| USB2
    B -->|regularly| S3
    PH -->|weekly| S3
```

| What | How often |
|---|---|
| All VMs and LXCs (vzdump) | Weekly |
| App databases | Daily, with an integrity check |
| ZFS snapshots of photos and archive | Daily |
| Offline USB disks, encrypted | Every time a disk is plugged in |
| Offsite copy, encrypted before upload | Weekly |

Each layer covers a different accident:

| Accident | Copy that helps |
|---|---|
| A file deleted by mistake | ZFS snapshot |
| A failed update | Last vzdump |
| One dead disk in `tank` or `fast` | RAIDZ1 or mirror, no restore needed |
| Ransomware, power surge, several dead disks | Offline USB disk |
| Fire or theft | S3 Glacier |

## Details worth copying

- **Database backups are verified.** SQLite databases are copied with `.backup` while running and tested with `integrity_check`.
  Encrypted archives are decrypted again right after writing. Example: [`backup.sh`](../home/vaultwarden-backup/backup.sh).
- **USB copies start by themselves.** Plugging in the disk starts an incremental copy, then the pool is exported and a phone
  notification says it is safe to unplug. Published as [zfs-usb-backup](https://github.com/Rian31337/zfs-usb-backup).
- **Offsite copies are cheap.** Each dataset is one incremental `zfs send` stream per week instead of thousands of small files,
  because Deep Archive charges per request.
- **The offsite key cannot delete.** The server may only add and read backups, so a break-in cannot erase them.
- **Missing backups raise an alert**, see [Monitoring](monitoring.md).
