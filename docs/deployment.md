# Deployment

[← Back to README](../README.md)

## From a change to a running service

```mermaid
flowchart TB
    PR[Pull request] --> CHK{Mirror check:<br/>safe to publish?}
    CHK -- no --> PR
    CHK -- yes --> MERGE[Merge to main]
    MERGE --> CLICK[Start the Jenkins job]
    CLICK --> DIFF[Find folders changed since<br/>the last successful build]
    DIFF --> SEC[Fill in secrets<br/>from Ansible Vault]
    SEC --> TEST[Copy files over SSH,<br/>validate some configs]
    TEST --> UP[docker compose pull<br/>docker compose up -d]
    UP --> OK([Done])
    SEC -- missing secret --> STOP([Stop before touching<br/>any server])
    TEST -- invalid config --> STOP2([Stop before the restart])
```

- **Only what changed is deployed.** One folder is one service.
- **Nothing is lost after a failed build.** Changes are compared with the last *successful* build, so the next one catches up.
- **Checks along the way.** Prometheus and Alertmanager configuration is validated before the restart. For some services the build
  fails if they do not work afterwards, for example when a backup container did not make its first backup.

There are two pipelines:

| Pipeline | Deploys | How |
|---|---|---|
| [`Jenkinsfile.remote`](../infrastructure/jenkins/Jenkinsfile.remote) | Infra VM, apps VM, Immich, Frigate and Jellyfin | Over SSH |
| [`Jenkinsfile.local`](../infrastructure/jenkins/Jenkinsfile.local) | The Jenkins VM itself | Locally; Jenkins restarts last, when no build is running |

## Secrets

```mermaid
flowchart LR
    V[("vault.yml<br/>encrypted in Git")] --> R[render_secrets.py]
    F["config file with<br/>__VAULT_name__"] --> R
    K[Vault password<br/>kept outside Git] --> R
    R --> O[Finished file<br/>in the build workspace] --> S[Server]
```

- Git contains only placeholders. [`render_secrets.py`](../scripts/render_secrets.py) fills them in during the build.
- A wrong password or an unknown name stops the build before any file is copied.

## Adding a service

1. Create `home/<name>/docker-compose.yaml`. Set `container_name`, which the container alerts rely on, and add a health check if you can.
2. Add secrets to the vault and use `__VAULT_name__` in the files.
3. Add the folder to the change detection and deploy stages in `Jenkinsfile.remote`.
4. Add the address to the [`Caddyfile`](../infrastructure/caddy/Caddyfile) and a local DNS record in Pi-hole.
5. Add a rule or an OIDC client to [Authelia](../infrastructure/authelia/configuration.yml), and the group `app-<name>` in LLDAP.
6. Add the address to the availability checks in [`prometheus.yml`](../monitoring/prometheus/prometheus.yml) and a tile to
   [Homepage](../infrastructure/homepage/config/services.yaml).
7. Decide how the data is backed up. The weekly VM backup covers it, but a database may need a daily copy.
