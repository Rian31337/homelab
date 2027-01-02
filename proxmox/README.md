# Proxmox (`10.10.10.69`) — guest configs

Snapshot of the Proxmox guest configuration files, kept for documentation and disaster recovery.
**Not deployed by Jenkins** — Proxmox remains the source of truth; refresh this copy after
changing a guest (see below).

| File | Proxmox path | Guest |
|------|--------------|-------|
| `lxc/100.conf` | `/etc/pve/lxc/100.conf` | LXC 100 `pi-hole` — `10.10.10.70` |
| `lxc/400.conf` | `/etc/pve/lxc/400.conf` | LXC 400 `fileserver` (NAS) — `10.10.10.71` |
| `lxc/401.conf` | `/etc/pve/lxc/401.conf` | LXC 401 `immich` — `10.10.10.72` |
| `lxc/402.conf` | `/etc/pve/lxc/402.conf` | LXC 402 `frigate` — `10.10.10.73` |
| `lxc/403.conf` | `/etc/pve/lxc/403.conf` | LXC 403 `tailscale` — `10.10.10.74` |
| `lxc/404.conf` | `/etc/pve/lxc/404.conf` | LXC 404 `jellyfin` — `10.10.10.75` |
| `qemu-server/101.conf` | `/etc/pve/qemu-server/101.conf` | VM 101 `Jenkins` — `10.10.10.97` |
| `qemu-server/102.conf` | `/etc/pve/qemu-server/102.conf` | VM 102 `InfMon` (infra-monitoring) — `10.10.10.26` |
| `qemu-server/103.conf` | `/etc/pve/qemu-server/103.conf` | VM 103 `Applications` (apps) — `10.10.10.21` |
| `qemu-server/104.conf` | `/etc/pve/qemu-server/104.conf` | VM 104 `haos` (Home Assistant OS) — `10.10.10.87` |
| `storage.cfg` | `/etc/pve/storage.cfg` | Storage definitions (`local`, `local-lvm`, `tank-backups`) |
| `jobs.cfg` | `/etc/pve/jobs.cfg` | Scheduled backup job `weekly-all` |

VM IPs are set inside the guests (no cloud-init), so they don't appear in the `qemu-server` files.
ZFS pools (`tank`, `fast`, `nvr`) live on the host and are bind-mounted into the LXCs (`mpX`) —
see the NAS / Immich / Frigate sections in the main [README](../README.md).

## Boot order

Every guest has `onboot: 1` — after a Proxmox reboot everything comes back on its own, in this
order (`startup: order=N,up=S` — lower `order` starts first, `up` = seconds to wait before the
next guest; shutdown goes in reverse):

| Order | Guest | `up` | Why |
|-------|-------|------|-----|
| 1 | LXC 403 `tailscale` | – | remote access first, so a reboot can be watched from outside |
| 1 | LXC 100 `pi-hole` | 5s | DNS for everything else |
| 2 | LXC 400 `fileserver` (NAS) | 15s | Samba shares used by the apps VM (CIFS volumes) and Proxmox backups |
| 3 | VM 102 `InfMon` | 30s | Caddy (`*.example.com`), monitoring |
| 4 | VM 104 `haos` | 10s | Home Assistant |
| 5 | VM 103 `Applications` | 30s | apps (needs NAS + Caddy) |
| 6 | LXC 401 `immich`, LXC 402 `frigate`, LXC 404 `jellyfin` | – | heavy, nothing depends on them |
| 7 | VM 101 `Jenkins` | – | last — not needed for anything to run |

Containers inside the guests come back via Docker's `restart: unless-stopped` (all compose files)
and enabled systemd services (`docker`, `tailscaled`, `pihole-FTL`, `smbd`).

```bash
pct set <id> --onboot 1 --startup order=N,up=S   # LXC
qm  set <id> --onboot 1 --startup order=N,up=S   # VM
```

All VMs have `agent: enabled=1` (`qemu-guest-agent` installed in every guest) — clean shutdown and
`qm guest exec <id> -- <cmd>` work for all of them.

## Guest backups (vzdump)

Storage `tank-backups` → `/tank/backups/vzdump` (ZFS `tank`, `is_mountpoint /tank/backups`, so
nothing is written to the rootfs if the pool isn't imported), `prune-backups keep-last=3`.
Bind-mounted ZFS datasets (`mpX`: photos, recordings, share) are **not** included — photos have
their own offline copy (`usb-backup/`).

```bash
pvesm add dir tank-backups --path /tank/backups/vzdump --content backup \
  --is_mountpoint /tank/backups --prune-backups keep-last=3
vzdump --all --storage tank-backups --mode snapshot --compress zstd   # manual, e.g. before upgrades
```

**Scheduled job `weekly-all`** (`/etc/pve/jobs.cfg`): every Sunday 03:00, all guests, snapshot
mode, zstd, keep last 3 (~33 GB per run). The whole `tank/backups` dataset is also copied to a
dedicated offline USB disk (pool `usbvms`) by `usb-backup/`.

```bash
pvesh create /cluster/backup --id weekly-all --schedule "sun 03:00" --all 1 --storage tank-backups \
  --mode snapshot --compress zstd --prune-backups keep-last=3 --notification-mode notification-system \
  --notes-template "{{guestname}} - cotygodniowa" --enabled 1
```

**Notifications** (`/etc/pve/notifications.cfg`): webhook target `ha-webhook` → the same HA webhook
as `usb-backup` (URL from `/etc/usb-backup.conf`, not in git; body
`{"title":"Proxmox: {{ severity }}","message":"{{ title }}"}`), matcher `ha-backups-errors`
(mode any: `type=vzdump` or severity `error`) → push to the phone after every backup job and on
any Proxmox error. Test: `pvesh create /cluster/notifications/targets/ha-webhook/test`.

Restore: GUI → storage `tank-backups` → *Backups* → *Restore*, or
`qmrestore /tank/backups/vzdump/dump/vzdump-qemu-<id>-….vma.zst <id>` /
`pct restore <id> /tank/backups/vzdump/dump/vzdump-lxc-<id>-….tar.zst --storage local-lvm`.

## Refresh the snapshot

```bash
cd proxmox
ssh root@10.10.10.69 'cd /etc/pve && tar cf - lxc/*.conf qemu-server/*.conf storage.cfg jobs.cfg' | tar xf -
git diff
```

## Restore

The configs only describe the guests — the disks (`local-lvm:vm-<id>-disk-*`) and the ZFS
datasets have to exist (restored from backup or recreated). With the disks in place:

```bash
scp proxmox/lxc/403.conf root@10.10.10.69:/etc/pve/lxc/403.conf      # LXC
scp proxmox/qemu-server/103.conf root@10.10.10.69:/etc/pve/qemu-server/103.conf  # VM
```

For a brand-new guest prefer the `pct create` commands in the main README (they create the disk too).
