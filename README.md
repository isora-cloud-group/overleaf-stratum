# Stratum-Overleaf · Collaborative LaTeX Studio
*(Ultra-Full TeX Live Scheme-Full · Stratum Core v3.0.0 Architecture)*

> **«Aislamiento por diseño, no por disciplina»** — *(“Isolation by design, not by discipline”)*  
> *Stratum is a reference architecture and tooling suite designed to reduce reliance on operational discipline when isolating workloads across Linux kernel network namespaces and `DOCKER-USER` firewall rules; it does not constitute a guarantee of security outcome.*
>
> 📖 **[Manual de Operación y Despliegue Paso a Paso](docs/MANUAL_DE_USO.md)** · 📜 **[Third-Party Notices (AGPL-3.0 / SSPL v1)](THIRD-PARTY-NOTICES.md)**

[![Architecture](https://img.shields.io/badge/Architecture-Stratum%20Core%20v3.0-4f46e5?style=for-the-badge&logo=docker&logoColor=white)](https://github.com/sandra-puerto/stratum-core)
[![Author](https://img.shields.io/badge/Copyright%20%26%20Architect-Sandra%20Gabriela%20Puerto%20Torres%20(SGPT)-f59e0b?style=for-the-badge&logo=shield&logoColor=white)](https://sandrapuerto.com)
[![Distributor](https://img.shields.io/badge/Distributor-Isora%20Cloud%20Group-0ea5e9?style=for-the-badge&logo=cloud&logoColor=white)](https://stratum.isora.com.co)
[![Engine](https://img.shields.io/badge/LaTeX-Overleaf%205.5.0%20%7C%20TeX%20Live%20Full-0284c7?style=for-the-badge&logo=overleaf&logoColor=white)](Dockerfile)
[![Cache](https://img.shields.io/badge/Cache-Valkey%208.1%20ACL%20(BSD--3)-dc2626?style=for-the-badge&logo=linux&logoColor=white)](THIRD-PARTY-NOTICES.md)
[![Security](https://img.shields.io/badge/Security-Zero%20Public%20Ports%20%7C%20Shell--Escape%20Off-emerald?style=for-the-badge)](SECURITY.md)
[![License](https://img.shields.io/badge/License-Apache--2.0-blue.svg?style=for-the-badge)](LICENSE)

**Product Suite:** Stratum Sovereign Multi-Tenant Architecture (`v3.0.0`)  
**Repository:** `stratum-overleaf` *(overleaf-stratum)*  
**Component:** `consumer-workload`  
**Revision:** `3.2.0` (`sharelatex/sharelatex:5.5.0`, `mongo:8.0`, `valkey/valkey:8.1-alpine`)  
**Status:** Production  

---

## 1. Overview & Honest 4-Scenario Support Matrix

This repository packages **Overleaf Community Edition (`5.5.0`)** with full TeX Live (`scheme-full`) for the **Stratum Architecture (`v3.0.0`)**. Every service in `docker-compose.yml` declares an explicit `profiles:` list so scenario topologies never collide.

### Supported Deployment Matrix (4 Explicit Scenarios + Optional Outbound)

| Profile (`--profile`) | Topology & Isolation Boundary | MongoDB 8.0 (`rs0`) | Valkey 8.1 (`ACL`) | Host Ports | Status |
|---|---|---|---|---|---|
| **`multi-org`** | Attaches `sharelatex` strictly to `stratum_${TENANT_ORG}_internal` | Central `stratum-core` via `stratum-database-nginx:27017` | Sovereign `stratum-org` Valkey (`valkey:6379`) | None | Supported |
| **`multi-org-dedicated`** | Dual-homed `sharelatex` (`stratum_${TENANT_ORG}_internal` + private `app_internal` `internal:true`) | Dedicated `mongo:27017` in `app_internal` | Dedicated `valkey:6379` in `app_internal` | None | **Recommended (Multi-Org)** |
| **`unique-org-dedicated`** | Dual-homed `sharelatex` (`stratum_applications` alias `app-${APP_PROJECT:-overleaf}` + private `app_internal` `internal:true`) | Dedicated `mongo:27017` in `app_internal` | Dedicated `valkey:6379` in `app_internal` | None | **Required & Recommended (Mono-Org)** |
| **`standalone`** | Local development/staging inside private `app_internal` (`internal:true`), zero core/org dependencies | Dedicated `mongo:27017` in `app_internal` | Dedicated `valkey:6379` in `app_internal` | `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` | Dev / Staging Only |

> **Why standard `unique-org` (without `app_internal`) is NOT offered:**  
> Overleaf requires both a **MongoDB Replica Set (`rs0`)** and a **RESP in-memory broker (Valkey)**. In mono-organization mode (`stratum-core/gateway --profile unique-org`), there is no per-tenant `stratum-org` Valkey broker, and Overleaf's LaTeX compilation surface must not share unsegmented database/cache engines. Therefore, mono-organization deployments **must** use **`unique-org-dedicated`**.

> **Optional Outbound SMTP (`docker-compose.outbound.yml`):**  
> Disabled by default (`app_internal`, `tenant_network`, and `stratum_applications` are all `internal: true`). If external SMTP relay delivery is needed in production (`multi-org`, `multi-org-dedicated`, `unique-org-dedicated`), attach `stratum_outbound` (`enable_icc=false`, `DOCKER-USER` restricted) solely to `sharelatex-*` via `-f docker-compose.yml -f docker-compose.outbound.yml`. Persistence engines (`mongo`, `valkey`) never attach to `stratum_outbound`.

---

## 2. Architecture & Confinement

Network isolation is implemented via **Linux kernel network namespaces (`internal: true`, `enable_ipv6: false`) and netfilter `DOCKER-USER` firewall rules** in `stratum-core`:

```mermaid
graph TB
    subgraph MultiOrg ["Multi-Org Dedicated (--profile multi-org-dedicated)"]
        OrgRouter["stratum-org-TENANT-nginx"]
        OrgNet(("stratum_TENANT_internal<br/>internal: true"))
        AppMO["sharelatex-multi-org-dedicated<br/>(alias: overleaf)"]
        OrgRouter -->|"L7 HTTP/WS :80"| OrgNet --> AppMO
    end

    subgraph UniqueOrg ["Mono-Org Dedicated (--profile unique-org-dedicated)"]
        GK["stratum-apps-gatekeeper<br/>(X-Stratum-Upstream: app-overleaf)"]
        AppsNet(("stratum_applications<br/>internal: true"))
        AppUO["sharelatex-unique-org-dedicated<br/>(alias: app-overleaf)"]
        GK -->|"L7 HTTP/WS :80"| AppsNet --> AppUO
    end

    subgraph AppPriv ["Private Workload Island: app_internal (internal: true, IPv6 off)"]
        Mongo[("mongo:8.0 (rs0 + keyFile)<br/>read_only: true | cap_drop: ALL")]
        Valkey[("valkey:8.1-alpine (ACL 999:1000)<br/>read_only: true | --aclfile")]
        AppMO -->|"mongo:27017 / valkey:6379"| Mongo
        AppMO --> Valkey
        AppUO -->|"mongo:27017 / valkey:6379"| Mongo
        AppUO --> Valkey
    end

    Outbound(("Optional stratum_outbound<br/>docker-compose.outbound.yml"))
    AppMO -.->|"SMTP only if enabled"| Outbound
    AppUO -.->|"SMTP only if enabled"| Outbound
```

### Key Security & Operational Features

- **Disabled Shell-Escape by Default (`CON-08`):** `ENABLE_SHELL_ESCAPE` defaults to `"false"` in `docker-compose.yml` and `.env.example`; `texmf.cnf` sets `shell_escape = 0`, removes `gnuplot` and `inkscape` from `shell_escape_commands`, and retains ImageMagick `PDF/EPS/PS/XPS` coder restrictions (`rights="none"`).
- **Zero Public Ports (`0.0.0.0` / `::` Prohibited):** Production profiles publish zero host ports. Only `--profile standalone` binds strictly to `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` (ADR-0007).
- **Hardened MongoDB 8.0 (`rs0`) & Valkey 8.1 (`ACL`):** In `*-dedicated` and `standalone`, `mongo:8.0` runs with `--replSet rs0 --keyFile /data/configdb/mongo-keyfile`, `read_only: true`, `cap_drop: [ALL]` + minimal entrypoint caps, and `no-new-privileges:true`; `mongo-init` runs with `HOME=/tmp`, `read_only: true`, `cap_drop: [ALL]` and provisions the scoped `readWrite` app user via `stdin`; `valkey/valkey:8.1-alpine` (BSD-3-Clause, ADR-0005) runs as `999:1000`, `read_only: true`, `--aclfile /tmp/users.acl` (`0600`) disabling `ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, `SLAVEOF`, and healthchecks via `REDISCLI_AUTH`.
- **Strict Build Context (`.dockerignore`):** Excludes `.env`, `.env.*`, `.git`, `data/`, `AUDITORIA.md`, and `*.log` from `docker build`.
- **Volatile Compilation RAM & Zombie Reaping:** `init: true` reaps orphaned LaTeX subprocesses (`pdflatex`, `biber`), while `/tmp` mounts `2048m` in `tmpfs` (`nosuid,nodev,exec`).

---

## 3. Prerequisites & Valkey Migration Notice

### 3.1 Upward Dependencies
- **For `multi-org` / `multi-org-dedicated`:** **[stratum-core](https://github.com/sandra-puerto/stratum-core)** (`init-core-networks.sh`, `stratum-firewall.sh`, `dmz/`, `database/` for `multi-org`) and **[stratum-org](https://github.com/sandra-puerto/stratum-org)** (`--profile multi-org --profile cache --profile tunnel`).
- **For `unique-org-dedicated`:** **[stratum-core](https://github.com/sandra-puerto/stratum-core)** (`dmz/` + `gateway/ --profile unique-org` creating `stratum_applications`).
- **For `standalone`:** Docker Engine `24.0+` and Docker Compose `v2.20+` only.

### 3.2 Mandatory Queue Drain Notice (Redis -> Valkey 8.1)
> [!WARNING]
> **Drain Active Sessions & Ephemeral State Before Migrating from Legacy Redis to Valkey 8.1:**  
> Stratum operates the in-memory broker without disk persistence (`--save "" --appendonly no`, ADR-0005). When upgrading an existing deployment from a legacy `redis` container to `valkey` (`valkey/valkey:8.1-alpine`), drain active jobs/sessions cleanly before stopping Redis and starting Valkey.  
> *(Nominative Notice: `OVERLEAF_REDIS_*`, `REDISCLI_AUTH`, and network alias `redis` are retained strictly as nominative references for RESP2/RESP3 wire-protocol compatibility with Valkey.)*

### 3.3 Host System Requirements

| Requirement | Minimum | Recommended | Notes |
|---|---|---|---|
| **Operating System** | Linux (`x86_64` / `arm64`) | Ubuntu 22.04+ / Debian 12+ | Network namespaces + `tmpfs` + `DOCKER-USER` |
| **Docker Engine / Compose** | `24.0+` / `v2.20+` | Latest stable | Explicit `--profile` support |
| **RAM** | 4 GB | 8 GB+ | `2048m` `tmpfs` `/tmp` + `2048 MB` Node V8 heap + MongoDB/Valkey |
| **Disk Space** | 18 GB free | 30 GB+ SSD/NVMe | TeX Live `scheme-full` image is ~11–13 GB |

---

## 4. Uniform Environment Contract (`.env.example`)

| Variable | Required | Default | Description |
|---|:---:|---|---|
| `APP_PROJECT` | Yes | `overleaf` | Generates `app-${APP_PROJECT}` alias on `stratum_applications` |
| `TENANT_ORG` | Yes | `tenant` | Organization slug (`stratum_${TENANT_ORG}_internal`, `app_internal`) |
| `APP_LOCAL_PORT` | Dev only | `8080` | Loopback port bound strictly on `127.0.0.1` under `--profile standalone` |
| `DB_HOST` / `MONGO_HOST` | Yes | `stratum-database-nginx` | Used in `multi-org`; `*-dedicated` & `standalone` force private `mongo:27017` |
| `DB_NAME` / `MONGO_DB_NAME` | Yes | `tenant_overleaf` | Scoped Overleaf database name (`<org>_overleaf`) |
| `DB_USER` / `MONGO_APP_USER` | Yes | `tenant_overleaf` | Scoped `readWrite` MongoDB username |
| `DB_PASSWORD` / `MONGO_APP_PASSWORD` | **Yes** | *(sample)* | Scoped MongoDB user password (percent-encoded safely at boot) |
| `MONGO_ROOT_USERNAME` / `MONGO_ROOT_PASSWORD` | Dedicated | `stratum_admin` | Root bootstrap credentials for `mongo` / `mongo-init` in `*-dedicated` / `standalone` |
| `CACHE_HOST` / `CACHE_PORT` | Yes | `valkey` / `6379` | RESP broker (`valkey` in `stratum-org` or `app_internal`) |
| `CACHE_PASSWORD` | **Yes** | *(sample)* | Valkey 8.1 ACL password (`VALKEY_PASSWORD` / `REDIS_PASSWORD` fallback supported) |
| `SHARELATEX_VERSION` | Yes | `5.5.0` | Pinned upstream `sharelatex/sharelatex` tag (no `:latest`) |
| `OVERLEAF_IMAGE` / `OVERLEAF_IMAGE_TAG` | Yes | `stratum-overleaf` / `3.2.0` | Built workload image name and tag |
| `MONGO_IMAGE` / `MONGO_VERSION` | Yes | `mongo` / `8.0` | Pinned MongoDB image |
| `STRATUM_CACHE_IMAGE` / `STRATUM_CACHE_VERSION` | Yes | `valkey/valkey` / `8.1-alpine` | Pinned Valkey image (BSD-3-Clause) |
| `OVERLEAF_SITE_URL` | **Yes** | `https://latex.example.com` | Public HTTPS URL (`http://127.0.0.1:8080` for `standalone`) |
| `OVERLEAF_SESSION_SECRET` | **Yes** | *(sample)* | 32-byte HMAC session cookie secret (`stratum secret -l 32`) |
| `OVERLEAF_INVITE_TOKEN_SECRET` | **Yes** | *(sample)* | 32-byte invite token secret (`stratum secret -l 32`) |
| `ENABLE_SHELL_ESCAPE` | No | `false` | **`CON-08`:** Keep `false`; setting `true` introduces LaTeX shell-escape risk |
| `OVERLEAF_DISABLE_PASSWORD_RESET` | No | `true` | Redirects `/user/password/reset` -> `/login` (`302`) to prevent enumeration |

---

## 5. Deployment Quickstart

### Step 1: Configure `.env`
```bash
cp .env.example .env && chmod 600 .env
# Generate 32-byte secrets with stratum-cli:
stratum secret -l 32 -n 4 -q
```
If using `multi-org`, provision the central MongoDB database/user first:
```bash
stratum db create <org> overleaf -e mongo
```

### Step 2: Build Image & Validate Compose
```bash
docker compose --env-file .env --profile unique-org-dedicated config --quiet
docker compose --env-file .env --profile unique-org-dedicated build
```
*(Building TeX Live `scheme-full` downloads 4,500+ CTAN packages and takes 25–45 minutes on first build.)*

### Step 3: Launch Exactly One Scenario Profile
```bash
# A. Mono-Org (Required/Recommended):
docker compose --profile unique-org-dedicated up -d
stratum route unique-org overleaf --port 80 --domain latex.example.com --check

# B. Multi-Org Dedicated (Recommended for Multi-Org):
docker compose --profile multi-org-dedicated up -d
stratum route add <org> overleaf --domain latex.example.com --target overleaf:80 --max-body 250M

# C. Multi-Org Standard (shared core Mongo + org Valkey):
docker compose --profile multi-org up -d

# D. Local Standalone Development (127.0.0.1:8080 only):
docker compose --profile standalone up -d

# Optional External SMTP Relay (production profiles only):
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --profile unique-org-dedicated up -d
```

### Step 4: Create Admin User & Verify Isolation
```bash
# Create initial admin (replace container name per active profile):
docker exec -it stratum-app-overleaf /bin/bash -c \
  "cd /overleaf/services/web && bin/grunt user:create-admin --email=admin@example.com"

# Audit isolation with stratum-cli:
stratum doctor --live-probes
```

---

## 6. Shared Responsibility & Residual Risks

- **Network Namespace Boundary:** Stratum enforces isolation between organizations (`stratum-org`), between `cloudflared` and applications, and inside private `app_internal` (`internal: true`) networks using Linux kernel network namespaces and `DOCKER-USER`.
- **Shared Segment (`multi-org` standard):** In standard `multi-org` (without `-dedicated`), workloads within the same organization share `stratum_${TENANT_ORG}_internal`. **The deploying operator assumes shared responsibility for intra-organization lateral risk** and should deploy Overleaf using **`multi-org-dedicated`** or **`unique-org-dedicated`** so its MongoDB and Valkey stay confined inside `app_internal`.
- **LaTeX Compiler Surface (`ENABLE_SHELL_ESCAPE`):** Setting `ENABLE_SHELL_ESCAPE=true` lets project authors run whitelisted external tools (`shell_escape_commands`). Only enable this for trusted users, and never treat container sandboxing as immunity against unknown LaTeX/Ghostscript vulnerabilities.
- **Standalone Mode (`127.0.0.1`):** Never override `127.0.0.1` with `0.0.0.0` or run `--profile standalone` alongside production Stratum stacks.

---

## 7. Author & Ownership

* **Architecture & Systems Design:** Sandra Gabriela Puerto Torres (SGPT)
* **Commercial Brand & Distributor:** Isora Cloud Group
* **AI Implementation & Engineering:**
  * **Google Antigravity AI:** Lead agentic architecture, v3.0.0 scenario isolation, Valkey 8.1 ACL migration & security hardening.
  * **DeepSeek:** Initial v1 foundational synthesis.
* **Websites:** [https://stratum.isora.com.co](https://stratum.isora.com.co) · [https://sandrapuerto.com](https://sandrapuerto.com)
* **General Inquiries:** [contact@isora.com.co](mailto:contact@isora.com.co)
* **Security Operations:** [security@isora.com.co](mailto:security@isora.com.co)
* **Legal & IP:** [legal@isora.com.co](mailto:legal@isora.com.co)

---

## 8. License & Legal Notices

This orchestration harness, Dockerfile, and documentation are licensed under the **Apache License, Version 2.0 (Apache-2.0)** — see [LICENSE](LICENSE).  
Upstream third-party software (including **Overleaf Community Edition** under **AGPL-3.0** and **MongoDB Server** under **SSPL v1**) remains governed by its respective upstream licenses; see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for commercial deployment review flags (`[LEGAL-REVIEW-REQUIRED]`).

> **No Guarantee of Outcome (Obligación de medio, no de resultado):** Provided **"AS IS"** without warranties of any kind. Operators remain solely responsible for host security, user access governance, and legal compliance review.
