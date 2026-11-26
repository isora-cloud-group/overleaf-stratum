# Stratum-Overleaf · Collaborative LaTeX Studio
*(Ultra-Full TeX Live Scheme-Full · Stratum Core v3.1.0 Architecture · Revision `3.2.0`)*

> **«Aislamiento por diseño, no por disciplina»** — *(“Isolation by design, not by discipline”)*  
> *Stratum is a reference architecture and tooling suite designed to reduce reliance on operational discipline when isolating workloads across Linux kernel network namespaces (`internal: true`) and `DOCKER-USER` firewall rules; it does not constitute a guarantee of security outcome.*
>
> 📖 **[Manual de Operación y Despliegue Paso a Paso](docs/MANUAL_DE_USO.md)** · 📜 **[Third-Party Notices (AGPL-3.0 / SSPL v1 / BSD-3-Clause)](THIRD-PARTY-NOTICES.md)**

[![Architecture](https://img.shields.io/badge/Architecture-Stratum%20Core%20v3.1-4f46e5?style=for-the-badge&logo=docker&logoColor=white)](https://github.com/isora-cloud-group/stratum-core)
[![Architect & Designer](https://img.shields.io/badge/Architect%20%26%20Designer-Sandra%20Gabriela%20Puerto%20Torres%20(SGPT)-f59e0b?style=for-the-badge&logo=shield&logoColor=white)](https://www.linkedin.com/in/sandra-puerto/)
[![Umbrella Organization](https://img.shields.io/badge/Umbrella%20Org-Isora%20Cloud%20Group-0ea5e9?style=for-the-badge&logo=cloud&logoColor=white)](https://stratum.isora.com.co)
[![Engine](https://img.shields.io/badge/LaTeX-Overleaf%205.5.0%20%7C%20TeX%20Live%20Full-0284c7?style=for-the-badge&logo=overleaf&logoColor=white)](Dockerfile)
[![Cache](https://img.shields.io/badge/Cache-Valkey%208.1%20ACL%20(BSD--3)-dc2626?style=for-the-badge&logo=linux&logoColor=white)](THIRD-PARTY-NOTICES.md)
[![Security](https://img.shields.io/badge/Security-Zero%20Public%20Ports%20%7C%20Shell--Escape%20Off-emerald?style=for-the-badge)](SECURITY.md)
[![License](https://img.shields.io/badge/License-Apache--2.0-blue.svg?style=for-the-badge)](LICENSE)

**Product Suite:** Stratum Sovereign Multi-Tenant Architecture (`v3.1.0`)  
**Repository:** `stratum-overleaf` *(overleaf-stratum)*  
**Component:** `consumer-workload`  
**Revision:** `3.2.0` (`sharelatex/sharelatex:5.5.0`, `mongo:8.0`, `valkey/valkey:8.1-alpine`)  
**Status:** Production

---

## 1. Overview & Supported Deployment Modes (No `delegated` Mode)

This repository packages **Overleaf Community Edition (`5.5.0`)** with full TeX Live (`scheme-full`) for the **Stratum Architecture (`v3.1.0`)**. Every service in `docker-compose*.yml` declares an explicit `profiles:` list so topologies never collide. Single-organization deployments instantiate a single-tenant `stratum-org` island (`tunnel/` + org router) and deploy Overleaf under **`--profile isolated`**.

### Supported Deployment Matrix (`isolated` & `test` + Optional Outbound)

| Profile (`--profile`) | Topology & Isolation Boundary | MongoDB `8.0` (`rs0`) | Valkey `8.1` (`ACL`) | Host Ports | Status |
|---|---|---|---|---|---|
| **`isolated`** | Dual-homed `sharelatex-isolated` (`tenant_network` `stratum_${TENANT_ORG}_internal` + private `app_internal` `internal:true`) | Dedicated `mongo:27017` inside `app_internal` | Dedicated `valkey:6379` inside `app_internal` | None | **Production (Single- & Multi-Org)** |
| **`test`** | Local development/CI inside private `app_internal` (`internal:true`) + `test_local` (`enable_icc=false`) | Dedicated `mongo:27017` inside `app_internal` | Dedicated `valkey:6379` inside `app_internal` | `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` | Local Dev / CI Only |
| `docker-compose.outbound.yml` *(OFF by default)* | Attaches **exclusively `sharelatex-isolated`** to `stratum_outbound` (`enable_icc=false`, `DOCKER-USER` filtered) | N/A | N/A | None | Optional Production SMTP Relay |

> **Why `delegated` mode is intentionally omitted:**  
> Overleaf requires both a **MongoDB Replica Set (`rs0`)** (oplog tailing/transactions) and a **RESP in-memory broker (Valkey)**. Sharing an external L4 database proxy or organization Valkey bus while compiling untrusted LaTeX jobs widens lateral blast radius; `stratum-core/tests/validate_specs.py` restricts `stratum-overleaf` strictly to **`isolated`** and **`test`**.

---

## 2. Architecture & Confinement

```mermaid
graph TB
    subgraph CoreOrg ["Ingress (stratum-core + stratum-org)"]
        TUN["stratum-org/tunnel (cloudflared)"] -->|"Bay /28"| NPM["Central NPM (10.201.0.10 / stratum_dmz)"]
        NPM -->|"L7 HTTP/WS :80"| ORG["stratum-org Nginx Router"]
        ORG -->|"tenant_network (internal: true)"| APP["sharelatex-isolated<br/>(aliases: overleaf, app-overleaf)"]
    end

    subgraph AppPriv ["Private Workload Island: app_internal (internal: true, IPv6 off)"]
        Mongo[("mongo:8.0 (rs0 + keyFile)<br/>read_only: true | cap_drop: ALL")]
        MongoInit["mongo-init (rs0 & readWrite user)<br/>read_only: true | cap_drop: ALL"]
        Valkey[("valkey:8.1-alpine (ACL 999:1000)<br/>read_only: true | --aclfile")]
        APP -->|"mongo:27017 / valkey:6379"| Mongo
        APP --> Valkey
        MongoInit -.-> Mongo
    end

    Outbound(("Optional stratum_outbound<br/>docker-compose.outbound.yml"))
    APP -.->|"SMTP relay only if enabled"| Outbound
```

### Key Security & Operational Features (`3.2.0`)
- **Disabled Shell-Escape by Default (`CON-08`):** `ENABLE_SHELL_ESCAPE` defaults to `"false"`; `texmf.cnf` sets `shell_escape = 0`, `openout_any = p`, removes `gnuplot` and `inkscape` from `shell_escape_commands`, and retains ImageMagick `PDF/EPS/PS/XPS` coder restrictions.
- **Zero Public Ports (`0.0.0.0` / `::` Prohibited):** `isolated` publishes zero host ports. Only `--profile test` binds strictly to `127.0.0.1:${APP_LOCAL_PORT:-8080}:${APP_PORT:-80}` (documented loopback exception alongside the core NPM admin panel bind).
- **Hardened MongoDB 8.0 (`rs0`) & Valkey 8.1 (`ACL`):** `mongo:8.0` runs `--replSet rs0 --keyFile /data/configdb/mongo-keyfile`, `read_only: true`, `cap_drop: [ALL]` + minimal caps, and `no-new-privileges:true`; `mongo-init` provisions the scoped `readWrite` app user via `stdin`; `valkey/valkey:8.1-alpine` (BSD-3-Clause) runs as `999:1000`, `read_only: true`, `--aclfile /tmp/users.acl` (`0600`) with a dedicated `healthcheck` user (`-@all +ping`) and password-authenticated `default` user disabling `-@dangerous`, `ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, `SLAVEOF`, and `KEYS`.
- **Strict Build Context & Git Hygiene (`.dockerignore` / `.gitignore`):** Excludes `.env*`, `.git`, `data/`, `AUDIT*.md`, `AUDITORIA*.md`, and `*.log`.

---

## 3. Prerequisites & Valkey Migration Notice

- **Production (`--profile isolated`):** Deploy Tier 1 **`stratum-core`** (`init-core-networks.sh`, `stratum-firewall.sh`, `dmz/`, `gateway/`) and Tier 2 **`stratum-org`** (`<org>` island + `tunnel/`), creating `stratum_${TENANT_ORG}_internal`.
- **Local Development / CI (`--profile test`):** Docker Engine `24.0+` and Docker Compose `v2.20+` (4 GB+ RAM, 18 GB+ free disk due to ~11–13 GB TeX Live `scheme-full` image).

> [!WARNING]
> **Drain Active Sessions Before Migrating from Redis to Valkey 8.1:**  
> Stratum operates Valkey without disk persistence (`--save "" --appendonly no`, ADR-0005). Drain active editing sessions cleanly before switching from legacy Redis to `valkey/valkey:8.1-alpine`. Residual identifiers (`OVERLEAF_REDIS_*`, `REDISCLI_AUTH`, alias `redis`) are strictly nominative for RESP2/RESP3 compatibility.

---

## 4. Deployment Quickstart

### Step 1: Configure `.env`
```bash
cp .env.example .env && chmod 600 .env
# Generate 32-byte secrets for DB_PASSWORD, MONGO_ROOT_PASSWORD, CACHE_PASSWORD,
# VALKEY_HEALTHCHECK_PASSWORD, OVERLEAF_SESSION_SECRET, OVERLEAF_INVITE_TOKEN_SECRET:
stratum secret -l 32 -n 6 -q
```

### Step 2: Validate & Build Image
```bash
docker compose --env-file .env.example --profile isolated config --quiet
docker compose --env-file .env --profile isolated build
```

### Step 3: Launch Exactly One Mode
```bash
# A. Production Isolated Mode (single-org or multi-org):
docker compose --profile isolated up -d
stratum route add <org> overleaf --domain latex.example.com --target overleaf:80 --max-body 250M

# B. Production Isolated + Optional External SMTP Relay:
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --profile isolated up -d

# C. Local Development / CI Test Mode (127.0.0.1:8080 only):
docker compose --profile test up -d
```

### Step 4: Create Admin User & Verify Isolation
```bash
docker exec -it stratum-app-${TENANT_ORG:-tenant}-overleaf-isolated /bin/bash -c \
  "cd /overleaf/services/web && bin/grunt user:create-admin --email=admin@example.com"

stratum doctor --live-probes
```

---

## 5. Architecture, Responsibility & Legal Notices

* **Architecture & Systems Design:** Sandra Gabriela Puerto Torres (SGPT) *(architect and designer; not the code creator)* · **Umbrella Organization:** Isora Cloud Group *(non-commercial project organization; released freely to the community)*
* **Code Generation & AI Engineering:** Google Antigravity AI · DeepSeek *(initial v1 code generation)*
* **Websites & Contacts:** [https://stratum.isora.com.co](https://stratum.isora.com.co) · [https://sandrapuerto.com](https://sandrapuerto.com) · [contact@isora.com.co](mailto:contact@isora.com.co) · [security@isora.com.co](mailto:security@isora.com.co) · [legal@isora.com.co](mailto:legal@isora.com.co)
* **License:** Apache License, Version 2.0 ([LICENSE](LICENSE)). Upstream **Overleaf CE (AGPL-3.0)** and **MongoDB Server (SSPL v1)** remain governed by their respective upstream licenses; see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) (`[LEGAL-REVIEW-REQUIRED]`).

> **No Guarantee of Outcome (Obligación de medio, no de resultado):** Provided **"AS IS"** without warranties of any kind. Operators remain solely responsible for host security, user access governance, `ENABLE_SHELL_ESCAPE` policy, and legal compliance review.
