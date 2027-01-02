#!/usr/bin/env python3
"""Metryki hosta Proxmox, ktorych nie ma w node_exporterze: ZFS, LVM-thin, VM/LXC i wiek kopii zapasowych.

Zapisuje plik dla kolektora "textfile" node_exportera. Odpalane co minute przez homelab-metrics.timer.
Podglad bez zapisu: homelab-metrics --stdout
"""
import glob
import json
import os
import re
import subprocess
import sys

OUT = "/var/lib/prometheus/node-exporter/homelab.prom"
DUMP_DIR = "/tank/backups/vzdump/dump"
# Wszystkie te pliki sa zapisywane tylko po udanej kopii, wiec liczy sie data modyfikacji.
LAST_SUCCESS = {
    "glacier": "/var/lib/glacier-backup/last_success",
    "vaultwarden": "/tank/backups/vaultwarden/last_success",
    "2fauth": "/tank/backups/2fauth/last_success",
    "auth": "/tank/backups/auth/last_success",
    "usbbackup": "/var/lib/usb-backup/usbbackup/last_success",
    "usbvms": "/var/lib/usb-backup/usbvms/last_success",
}

samples = {}


def add(name, value, **labels):
    text = ",".join(
        '%s="%s"' % (k, str(v).replace("\\", "\\\\").replace('"', '\\"')) for k, v in labels.items()
    )
    samples.setdefault(name, []).append("%s{%s} %s" % (name, text, value))


def run_json(*cmd):
    return json.loads(subprocess.run(cmd, check=True, capture_output=True, text=True, timeout=30).stdout)


def leaves(vdev):
    children = vdev.get("vdevs")
    if not children:
        yield vdev
        return
    for child in children.values():
        yield from leaves(child)


def zfs():
    for pool, data in run_json("zpool", "status", "-jp", "--json-int")["pools"].items():
        add("homelab_zfs_pool_online", int(data["state"] == "ONLINE"), pool=pool)
        add("homelab_zfs_pool_data_errors", data.get("error_count", 0), pool=pool)
        root = data["vdevs"][pool]
        add("homelab_zfs_pool_size_bytes", root["total_space"], pool=pool)
        add("homelab_zfs_pool_allocated_bytes", root["alloc_space"], pool=pool)
        for dev in leaves(root):
            for kind in ("read", "write", "checksum"):
                add("homelab_zfs_device_errors", dev.get(kind + "_errors", 0), pool=pool, device=dev["name"], type=kind)
        scan = data.get("scan_stats") or {}
        if scan.get("function") == "SCRUB" and scan.get("state") == "FINISHED":
            add("homelab_zfs_last_scrub_timestamp_seconds", scan["end_time"], pool=pool)


def lvm():
    report = run_json(
        "lvs", "--reportformat", "json", "-o", "vg_name,lv_name,data_percent,metadata_percent",
        "-S", "segtype=thin-pool",
    )
    for lv in report["report"][0]["lv"]:
        pool = "%s/%s" % (lv["vg_name"], lv["lv_name"])
        add("homelab_lvm_thinpool_data_percent", lv["data_percent"], pool=pool)
        add("homelab_lvm_thinpool_metadata_percent", lv["metadata_percent"], pool=pool)


def onboot(kind, vmid):
    folder = "qemu-server" if kind == "qemu" else "lxc"
    with open("/etc/pve/%s/%s.conf" % (folder, vmid)) as conf:
        # sekcje [snapshot] powtarzaja ustawienia z chwili snapshotu
        current = conf.read().split("\n[", 1)[0]
    return int(re.search(r"^onboot:\s*1\s*$", current, re.M) is not None)


def guests():
    newest = {}
    for path in glob.glob(DUMP_DIR + "/vzdump-*.zst"):
        match = re.match(r"vzdump-(?:qemu|lxc)-(\d+)-", os.path.basename(path))
        if match:
            vmid = int(match.group(1))
            newest[vmid] = max(newest.get(vmid, 0), int(os.path.getmtime(path)))

    for vm in run_json("pvesh", "get", "/cluster/resources", "--type", "vm", "--output-format", "json"):
        if vm.get("template"):
            continue
        labels = {"vmid": vm["vmid"], "guest": vm.get("name", vm["vmid"]), "type": vm["type"]}
        add("homelab_guest_up", int(vm.get("status") == "running"), **labels)
        add("homelab_guest_onboot", onboot(vm["type"], vm["vmid"]), **labels)
        add("homelab_guest_cpu_ratio", vm.get("cpu", 0), **labels)
        add("homelab_guest_memory_used_bytes", vm.get("mem", 0), **labels)
        add("homelab_guest_memory_max_bytes", vm.get("maxmem", 0), **labels)
        # Zajetosc dysku Proxmox zna tylko dla dzialajacych LXC, dla VM zwraca 0.
        if vm["type"] == "lxc" and vm.get("disk"):
            add("homelab_guest_disk_used_bytes", vm["disk"], **labels)
            add("homelab_guest_disk_max_bytes", vm["maxdisk"], **labels)
        # 0 = maszyna nie ma zadnej kopii
        add("homelab_backup_last_success_timestamp_seconds", newest.get(vm["vmid"], 0),
            backup="vzdump", guest=labels["guest"])


def backups():
    for name, path in LAST_SUCCESS.items():
        stamp = int(os.path.getmtime(path)) if os.path.exists(path) else 0
        add("homelab_backup_last_success_timestamp_seconds", stamp, backup=name, guest="")


def main():
    for section in (zfs, lvm, guests, backups):
        try:
            section()
            ok = 1
        except Exception as error:
            print("%s: %r" % (section.__name__, error), file=sys.stderr)
            ok = 0
        add("homelab_collector_success", ok, section=section.__name__)

    lines = []
    for name, rows in samples.items():
        lines.append("# TYPE %s gauge" % name)
        lines.extend(rows)
    text = "\n".join(lines) + "\n"

    if "--stdout" in sys.argv:
        sys.stdout.write(text)
        return
    # podmiana w calosci, zeby node_exporter nie przeczytal polowy pliku
    tmp = OUT + ".tmp"
    with open(tmp, "w") as out:
        out.write(text)
    os.chmod(tmp, 0o644)
    os.replace(tmp, OUT)


if __name__ == "__main__":
    main()
