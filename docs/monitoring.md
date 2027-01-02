# Monitoring

[← Back to README](../README.md)

## How it fits together

```mermaid
flowchart LR
    subgraph SRC[Sources]
        N[Hosts<br/>Node Exporter]
        PX[ZFS, LVM, guests, backups<br/>homelab-metrics]
        CO[Containers<br/>cAdvisor]
        WEB[Websites and certificates<br/>Blackbox]
        SM[Disk health<br/>Scrutiny]
        UN[Network<br/>UniFi Poller]
        AP[Caddy, Jenkins,<br/>Samba, Home Assistant]
    end
    SRC --> P[Prometheus<br/>30 days of data]
    P --> G[Grafana<br/>dashboards]
    P -->|alerts| AM[Alertmanager]
    AM --> K[Karma<br/>active alerts, silences]
    AM -->|webhook| HA[Home Assistant]
    HA --> PH([Phone])
    HA -.->|are you alive?| P
```

**Who watches the monitoring?** Home Assistant runs on another VM and asks Prometheus and Alertmanager every minute whether they are
healthy. If they go silent, it sends a notification itself.

## Alerts

All rules are in [`homelab.yml`](../monitoring/prometheus/rules/homelab.yml).

| Level | Meaning | Notification |
|---|---|---|
| `critical` | Something is down or data is at risk | Phone, repeated every 4 hours |
| `warning` | Look at it in the coming days | Phone, repeated every 3 days |
| `info` | Good to know | Only in Karma and Grafana |

| Area | What is watched |
|---|---|
| **Availability** | Hosts, exporters, every website through DNS and Caddy, certificates expiring within 14 days |
| **Hosts** | CPU, memory, out-of-memory kills, disk space and "full within 3 days", read-only file system, clock drift |
| **Guests** | VMs and LXCs that should be running, LXC disk space |
| **Containers** | Stopped, unhealthy, restarting in a loop, close to the memory limit |
| **Disks** | SMART status, growing bad sectors, cable errors, temperature, SSD wear |
| **ZFS and LVM** | Pool state, missing pools, device and data errors, free space, overdue scrubs, thin pool usage |
| **Backups** | Age of the last successful copy |
| **Network** | Internet down, unstable or slow, UniFi devices offline, router temperature |
| **Services** | Samba, failed Jenkins builds, 5xx errors in Caddy, rejected configuration |

Lessons built into the rules:

- **Measure the result, not the job.** Backup alerts check how old the last good copy is. A failed job and a job that never
  started look the same.
- **Alert when data is missing.** If a metrics source goes silent, its alerts would silently stop working, so that raises an alert too.
- **A running container may still be broken.** Failed health checks raise an alert, not only stopped containers.
- **401 is a good sign.** Pages behind SSO answer the probe with 401, which proves that Caddy and Authelia work. The app itself is
  covered by the container alerts.

## Metrics from the Proxmox host

Standard exporters do not show whether a ZFS pool is healthy or how old the backups are.
[`homelab-metrics.py`](../proxmox/node-exporter/homelab-metrics.py) is a small Python script without dependencies. Every minute it
writes these values to a file that Node Exporter publishes:

```text
homelab_zfs_pool_online{pool="tank"} 1
homelab_guest_up{vmid="401",guest="immich",type="lxc"} 1
homelab_backup_last_success_timestamp_seconds{backup="vzdump",guest="immich"} 1798493016
```

## Dashboards

| Dashboard | Shows |
|---|---|
| [Homelab overview](../monitoring/grafana/provisioning/dashboards/homelab-overview.json) | One screen: alerts, hosts, guests, pools, backup age |
| [Alerts](../monitoring/grafana/provisioning/dashboards/homelab-alerts.json) | Active alerts, their history, metrics with thresholds |
| [Caddy and availability](../monitoring/grafana/provisioning/dashboards/caddy-availability.json) | Traffic, errors, response times, uptime, certificates |
| Node Exporter, cAdvisor, Scrutiny, Samba, UniFi | Details of one area, mostly community dashboards |

Dashboards are files in Git, loaded by Grafana at start.
