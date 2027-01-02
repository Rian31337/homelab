# Access and single sign-on

[← Back to README](../README.md)

One account for everything. [Authelia](../infrastructure/authelia/configuration.yml) handles sign-in, LLDAP stores users and groups.

## Two ways to protect an app

```mermaid
flowchart TB
    Q{Does the app<br/>support OIDC?}
    Q -- yes --> O["<b>OIDC</b><br/>The app sends you to Authelia<br/>and gets your identity back"]
    Q -- no --> F["<b>Forward-auth</b><br/>Caddy asks Authelia<br/>before every request"]
    O --> O1[The app knows who you are:<br/>own account, own data]
    F --> F1[The app needs no login<br/>of its own]
```

| Method | Apps |
|---|---|
| **OIDC** | Grafana, Immich, Jellyfin, Ghostfolio, TREK, Stirling PDF, Vaultwarden, 2FAuth, Home Assistant, Jenkins, Portainer, Proxmox |
| **Forward-auth** | Homepage, Prometheus, Karma, Scrutiny, MySpeed, Mini QR, CDA Downloader, Frigate, LLDAP |

## Who can open what

```mermaid
flowchart LR
    U[User] --> G1[group app-immich] --> I[Immich]
    U --> G2[group app-grafana] --> GR[Grafana]
    AD[Administrator] --> G3[group admins] --> ALL[Everything]
    X[No group] -.-x D[Access denied]
```

- Every app has its own group named `app-<name>`. The default policy is **deny**.
- **Grant access**: add the user to the group. The account in the app is created at first sign-in.
- **Passkeys** and one-time codes are supported.

## Taking access away

Removing a user from a group stops new sign-ins, but apps with OIDC keep their own sessions. This is why
[lldap-access-sync](https://github.com/Rian31337/lldap-access-sync) runs regularly:

```mermaid
sequenceDiagram
    actor A as Administrator
    participant L as LLDAP
    participant S as access-sync
    participant P as App

    A->>L: Remove user from app-immich
    loop regularly
        S->>L: Who should have access?
        S->>P: Who has an account?
    end
    S->>P: Block the account, end its sessions
    Note over P: Data is kept
    A->>L: Add the user back
    S->>P: Restore access
```

User data is never deleted, so access can be given back at any time.
