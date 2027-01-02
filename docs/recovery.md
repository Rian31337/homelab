# Recovery

[← Back to README](../README.md)

Start with the smallest step that solves the problem.

```mermaid
flowchart TB
    Q1{What happened?}
    Q1 -- "Deleted or damaged files" --> A["Restore from a ZFS snapshot"]
    Q1 -- "A service broke after a change" --> B["Revert the change in Git<br/>and deploy"]
    Q1 -- "A VM or LXC does not work" --> C["Restore the last vzdump"]
    Q1 -- "A disk failed" --> D["Replace it, ZFS rebuilds"]
    Q1 -- "The server is gone" --> E["Rebuild from USB or S3"]
```

> [!IMPORTANT]
> If you build something similar, keep encryption passwords outside the server too. Encrypted backups are useless without them.

## A file from a snapshot

Snapshots are visible as read-only folders, nothing has to be restored first:

```bash
ls /tank/immich/.zfs/snapshot/
cp -a /tank/immich/.zfs/snapshot/<snapshot>/<path> /tank/immich/<path>
```

## A VM or an LXC

In Proxmox: storage `tank-backups` → *Backups* → *Restore*, or:

```bash
qmrestore /tank/backups/vzdump/dump/vzdump-qemu-<id>-<date>.vma.zst <id>
pct restore <id> /tank/backups/vzdump/dump/vzdump-lxc-<id>-<date>.tar.zst --storage local-lvm
```

ZFS datasets mounted into LXCs, such as photos, are **not** part of these backups and stay untouched.

## A password database

The archive is checked when it is created. To restore it, stop the app, unpack the archive into its data folder and start the app:

```bash
openssl enc -d -aes-256-cbc -pbkdf2 -iter 200000 \
  -in vaultwarden-<date>.tar.gz.enc -pass env:BACKUP_PASSPHRASE | tar xz
```

Remove old `db.sqlite3-wal` and `db.sqlite3-shm` files before starting Vaultwarden.

## A failed disk

`tank` and `fast` keep working with one disk missing. Find the failed one, replace it and watch the rebuild:

```bash
zpool status
zpool replace <pool> <old-disk> <new-disk>
```

If only the error counters went up, check the cable first. Cable problems show up in SMART as CRC errors.

## The whole server

Same order as the [boot order](architecture.md#boot-order): what others need comes first.

1. Install Proxmox, import the pools that survived, or create new ones.
2. Plug in the USB disk with guest backups and unlock it.
3. Restore Pi-hole and Tailscale, then the NAS, the infra VM and the apps VM.
4. Copy photos and the archive back from the other USB disk. Restore Immich and, if its database is gone, load one of its daily dumps.
5. Restore the remaining guests, Jenkins last.
6. Reinstall the host tools: metrics, disk health, USB and offsite backups.

```bash
zpool import -N <usb-pool> && zfs load-key <usb-pool>
zfs send <usb-pool>/immich@<snapshot> | zfs receive tank/immich
```

If the USB disks are gone too, the same data is in S3 Glacier Deep Archive. Retrieval has to be requested first, takes 12 to 48 hours
and costs money, so it is the last resort. The full copy is received first, then every increment in order.
