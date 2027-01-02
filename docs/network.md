# Network

[← Back to README](../README.md)

## Segments

```mermaid
flowchart TB
    W((Internet)) --- R[UniFi gateway<br/>router and firewall]

    R --- M
    R --- T
    R --- Q

    subgraph M[Main network]
        M1[Servers] ~~~ M2[Phones, laptops]
    end
    subgraph T[IoT VLAN]
        T1[TV] ~~~ T2[Smart devices]
    end
    subgraph Q[Guest VLAN]
        Q1[Visitors]
    end

    T1 -->|Jellyfin port only| M1
    M ==>|control devices| T
```

| Network | Can reach | Cannot reach |
|---|---|---|
| Main | Everything | – |
| IoT | Internet, DNS on the router, Jellyfin | The rest of the home network |
| Guest | Internet | The home network and other guests |

A cheap smart device can be compromised without putting photos or passwords within its reach.

## From a name to a service

```mermaid
sequenceDiagram
    actor U as You
    participant P as Pi-hole
    participant C as Caddy
    participant A as Authelia
    participant S as Service

    U->>P: Where is grafana.example.com?
    P-->>U: The address of Caddy
    U->>C: HTTPS request
    opt Services with forward-auth
        C->>A: Is this user allowed?
        A-->>C: Yes, and who it is
    end
    C->>S: Request over the home network
    S-->>U: Page, through Caddy
```

- **DNS**: service names exist only in Pi-hole. There are no public records for them.
- **Certificates**: Caddy gets real Let's Encrypt certificates with the DNS-01 challenge: it proves it owns the domain by adding
  a DNS record through the Cloudflare API. No port has to be open, and every device trusts the certificates.
- **Inside a VM**, Caddy reaches containers by name over a shared Docker network called `proxy`. Other machines are reached by `IP:port`.

Configuration: [`Caddyfile`](../infrastructure/caddy/Caddyfile), [`Dockerfile`](../infrastructure/caddy/Dockerfile) (Caddy with the Cloudflare plugin).

## Remote access

```mermaid
flowchart LR
    P([Phone<br/>away from home]) <-->|encrypted tunnel| T[Tailscale LXC<br/>subnet router]
    T --> L[The whole main network]
```

One LXC advertises the home network to Tailscale, so a signed-in phone or laptop reaches every service at its usual address.
It needs no port forwarding and survives changes of the public IP. It is not an exit node: normal internet traffic does not go through home.

Tailscale starts first after a reboot, so a restart can be watched from outside.
