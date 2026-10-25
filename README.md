# Stratum-Overleaf · Collaborative LaTeX Studio
*(Ultra-Full TeX Live 2026 Scheme-Full)*

> *"Enterprise collaborative LaTeX studio packaged for Stratum tenant isolation."*

[![Architecture](https://img.shields.io/badge/Architecture-Stratum%20Core%20v2.0-4f46e5?style=for-the-badge&logo=docker&logoColor=white)](https://github.com/sandra-puerto/stratum-core)
[![Author](https://img.shields.io/badge/Author-Sandra%20Puerto%20%7C%20Isora-f59e0b?style=for-the-badge&logo=linkedin&logoColor=white)](https://stratum.isora.com.co)
[![Engine](https://img.shields.io/badge/LaTeX-TeX%20Live%20Scheme--Full-0284c7?style=for-the-badge&logo=overleaf&logoColor=white)](https://www.overleaf.com)
[![Security](https://img.shields.io/badge/Security-Cap--Drop%20%7C%20No--New--Privileges-emerald?style=for-the-badge)](SECURITY.md)
[![License](https://img.shields.io/badge/License-FSL--1.1--Apache--2.0-blue.svg?style=for-the-badge)](LICENSE)

**Product Suite:** Stratum Sovereign Multi-Tenant Architecture  
**Repository:** `stratum-overleaf` *(overleaf-stratum)*  
**Component:** `consumer-workload`  
**Revision:** 3.1.0 (Ultra-Full Scheme-Full Unattended)  
**Status:** Production  

---

## 1. Overview

This repository provides a containerized **Overleaf Community Edition** deployment customized for the **Stratum Multi-Tenant Architecture**. It operates as an isolated **Consumer Workload (Tier 3)**, connecting seamlessly to tenant networks without exposing host ports or coupling to underlying platform infrastructure.

### Workload Services

| Service | Container | Role | Base Image | Wire Protocol / Port |
|---|---|---|---|---|
| `sharelatex` | `stratum-app-${TENANT_ORG}-overleaf` | Collaborative LaTeX editor, web application, compilation service | `overleaf-full:latest` (built from `Dockerfile`) | HTTP :80 (Internal to `stratum_${TENANT_ORG}_internal`) |
| `redis` | `stratum-app-${TENANT_ORG}-overleaf-redis` | Sovereign in-memory workspace cache, pub/sub, document mutex | `redis:7-alpine` | TCP :6379 (Internal to `stratum_${TENANT_ORG}_internal`) |

### Key Features

- **Ultra-Full TeX Live Ecosystem:** Includes full `scheme-full` (4,500+ CTAN packages), universal typography, Python Pygments (`minted`), ImageMagick, Inkscape, Ghostscript, and expanded TeX memory limits.
- **Sovereign In-Memory Pub/Sub:** Dedicated local Redis instance configured with strict 200MB memory cap and `allkeys-lru` eviction to mitigate OOM kernel panics.
- **Volatile Compilation Workspace:** Builds execute in an in-memory `tmpfs` RAM disk mounted at `/tmp` (1GB) with `exec` privileges, preventing SSD wear and disk exhaustion attacks.
- **Security Hardened:** Runs with `no-new-privileges: true`, `cap_drop: ALL`, minimal necessary capabilities, and zero published host ports (`0.0.0.0` or `127.0.0.1`).
- **Enumeration Defense:** Optional `OVERLEAF_DISABLE_PASSWORD_RESET=true` toggle that blocks `/user/password/reset` with an immediate redirect to `/login` when no SMTP relay is provisioned, preventing user enumeration.

---

## 2. Architecture & Confinement

Within the Stratum topology, this workload executes strictly inside the tenant organization's private bridge network. It does not publish ports to the Docker host; all ingress arrives through the Organization Boundary Router, and all database transactions route to MongoDB via the boundary egress proxy.

```mermaid
graph TB
    subgraph OrgNet ["Tenant Private Network: stratum_${TENANT_ORG}_internal"]
        Router["Organization Boundary Router<br/>(stratum-org)"]
        
        subgraph Workload ["Overleaf Workload Stack"]
            App["Overleaf Studio :80<br/>stratum-app-${TENANT_ORG}-overleaf"]
            Redis["Sovereign Redis :6379<br/>stratum-app-${TENANT_ORG}-overleaf-redis"]
            Vol[("Persistent Storage<br/>stratum-${TENANT_ORG}-overleaf-data")]
            Tmp["tmpfs /tmp (1GB RAM)<br/>Volatile TeX Cache"]
        end
        
        Router -->|L7 HTTP and WebSocket Ingress| App
        App -->|TCP :6379 PubSub and Mutex| Redis
        App --- Vol
        App --- Tmp
        App -->|TCP :27017 Split-Horizon Egress| Router
    end
```

---

## 3. Prerequisites

Before deploying this workload, the following components and dependencies must be satisfied:

### 3.1 Strict Upward-Only Dependencies (Tier 3 Workload Model)

In accordance with Stratum's **Upward-Only Dependency Model**, this Tier 3 Consumer Workload depends strictly UPWARD on the lower architectural tiers:

1. **[Stratum-Core](https://github.com/sandra-puerto/stratum-core)**  
   The foundational infrastructure layer. Must be running with its centralized persistence tier (MongoDB replica set `rs0` on port 27017) and the shared platform DMZ (`stratum_dmz`).
   
2. **[Stratum-Org](https://github.com/sandra-puerto/stratum-org)**  
   The Organization Island gateway for the tenant. Must be deployed to provision the private tenant bridge network (`stratum_${TENANT_ORG}_internal`), route inbound HTTPS/WebSocket traffic from the platform gateway, and proxy outbound Layer 4 database connections to `stratum-core`.

3. **[Stratum-CLI](https://github.com/sandra-puerto/stratum-cli)**  
   The administrative orchestration tool used to:
   - Provision the isolated tenant MongoDB database: `stratum db create <tenant_slug> overleaf --engine mongo`
   - Generate high-entropy cryptographic secrets: `stratum secret generate -l 32`
   - Register the ingress route in the organization boundary router: `stratum route add <tenant_slug> overleaf --domain latex.<tenant_domain>.com --target overleaf:80 --websocket --max-body 250M`

### 3.2 Host & System Requirements

| Requirement | Minimum | Recommended | Notes |
|---|---|---|---|
| **Operating System** | Linux (x86_64 or arm64) | Ubuntu 22.04 LTS / Debian 12 | Kernel with overlay2 and tmpfs support |
| **Docker Engine** | 24.0+ | Latest stable | Must support Compose V2 specification |
| **Docker Compose** | v2.20+ | Latest stable | Compose plugin (`docker compose`) |
| **Host Memory (RAM)** | 4 GB | 6–8 GB | 1 GB reserved for compilation RAM disk (`tmpfs`), 2 GB Node.js V8 heap |
| **Host Disk Space** | 15 GB free | 25 GB free | TeX Live `scheme-full` image size is ~11–13 GB uncompressed |

---

## 4. Configuration

All configuration is driven by standard environment variables defined in `.env`.

### 4.1 Environment Variables Reference

| Variable | Required | Default | Description |
|---|:---:|---|---|
| `TENANT_ORG` | **Yes** | `tenant-slug` | Alphanumeric slug identifying the tenant organization (e.g., `acme`) |
| `TENANT_NETWORK` | No | `stratum_${TENANT_ORG}_internal` | Name of the pre-provisioned tenant bridge network |
| `OVERLEAF_DATA_DIR` | No | `../containered/overleaf` | Sovereign host storage path outside the repo (resolves to `/opt/${TENANT_ORG}/containered/overleaf`) |
| `OVERLEAF_APP_NAME` | No | `Stratum Collaborative LaTeX Studio` | Application name displayed in the UI navigation bar |
| `OVERLEAF_SITE_URL` | **Yes** | — | Fully qualified domain URL (e.g., `https://latex.acme.com`) |
| `OVERLEAF_NAV_TITLE` | No | `LaTeX Studio` | Short title shown in the web browser navigation header |
| `MONGO_APP_USER` | **Yes** | `${TENANT_ORG}` | Scoped MongoDB username provisioned via `stratum-cli` |
| `MONGO_APP_PASSWORD` | **Yes** | — | Scoped MongoDB password |
| `MONGO_DB_NAME` | No | `${TENANT_ORG}_overleaf` | Scoped MongoDB database name |
| `MONGO_HOST` | No | `stratum-database-nginx` | Boundary hostname resolving to the organization egress proxy |
| `MONGO_PORT` | No | `27017` | Port of the MongoDB stream proxy |
| `MONGO_REPLICA_SET` | No | `rs0` | MongoDB Replica Set identifier |
| `REDIS_PASSWORD` | **Yes** | — | Strong password for the sovereign in-memory Redis instance |
| `OVERLEAF_SESSION_SECRET` | **Yes** | — | 32-byte cryptographic secret for signing user session cookies |
| `OVERLEAF_INVITE_TOKEN_SECRET` | **Yes** | — | 32-byte cryptographic secret for project invitation tokens |
| `OVERLEAF_DISABLE_PASSWORD_RESET` | No | `true` | When `true`, intercepts `/user/password/reset` with a redirect to `/login` to prevent user enumeration attacks |
| `LOG_LEVEL` | No | `warn` | Logging verbosity ceiling (`fatal`, `error`, `warn`, `info`, `debug`) |
| `OVERLEAF_MAX_OLD_SPACE_SIZE` | No | `2048` | Node.js V8 engine memory heap limit in MB |
| `OVERLEAF_EMAIL_FROM_ADDRESS` | No | *(empty)* | Outbound email sender address (enables SMTP when configured) |
| `OVERLEAF_EMAIL_SMTP_HOST` | No | *(empty)* | Outbound SMTP relay hostname |
| `OVERLEAF_EMAIL_SMTP_PORT` | No | `587` | Outbound SMTP relay port (`587` STARTTLS, `465` SSL/TLS) |
| `OVERLEAF_EMAIL_SMTP_USER` | No | *(empty)* | SMTP relay authentication username |
| `OVERLEAF_EMAIL_SMTP_PASS` | No | *(empty)* | SMTP relay authentication password |
| `OVERLEAF_EMAIL_SMTP_SECURE` | No | `false` | Set to `true` for implicit TLS (port 465), `false` for STARTTLS (587) |
| `OVERLEAF_EMAIL_SMTP_TLS_REJECT_UNAUTH`| No | `true` | Enforce strict TLS certificate verification for SMTP relay |
| `OVERLEAF_CPU_LIMIT` | No | `2.0` | Maximum CPU cores allocated to Overleaf compiler processes |
| `OVERLEAF_MEM_LIMIT` | No | `4G` | Hard memory ceiling for the Overleaf application container |
| `OVERLEAF_MEM_RESERVATION` | No | `1G` | Guaranteed memory reservation |
| `TZ` | No | `America/Bogota` | Timezone for compiler logs and timestamps |

---

## 5. Deployment Guide

### Step 1: Clone Repository & Create Environment File

```bash
git clone https://github.com/sandra-puerto/overleaf-stratum.git
cd overleaf-stratum
cp .env.example .env
chmod 600 .env
```

### Step 2: Configure Environment Variables

Edit `.env` with your tenant-specific values. You can generate cryptographically secure secrets using `stratum-cli` or `openssl`:

```bash
# Generate 32-byte hexadecimal secrets
openssl rand -hex 32 # Use for OVERLEAF_SESSION_SECRET
openssl rand -hex 32 # Use for OVERLEAF_INVITE_TOKEN_SECRET
openssl rand -hex 24 # Use for REDIS_PASSWORD
```

Ensure `MONGO_APP_USER`, `MONGO_APP_PASSWORD`, and `MONGO_DB_NAME` match the credentials generated during tenant onboarding in `stratum-core`.

### Step 3: Build the Ultra-Full Image

The image compiles TeX Live `scheme-full` along with Python Pygments and graphics tools. Run the build:

```bash
docker compose build
```

> **Note:** Building the full TeX Live distribution downloads ~4,500 packages and typically takes 25–45 minutes depending on CPU and network speed. Subsequent startups use the cached local image.

### Step 4: Launch the Services

```bash
docker compose up -d
```

### Step 5: Verify Service Health

Check that both containers start and pass their health checks:

```bash
docker compose ps
```

Expected output:
```text
NAME                                     STATUS                    PORTS
stratum-app-<tenant>-overleaf            Up (healthy)              80/tcp
stratum-app-<tenant>-overleaf-redis      Up (healthy)              6379/tcp
```

Inspect the logs if needed:
```bash
docker compose logs sharelatex --tail 50 -f
```

---

## 6. Administration & Operations

### 6.1 Creating the First Administrator Account

When SMTP is not configured or `OVERLEAF_DISABLE_PASSWORD_RESET=true` is enabled, the initial administrator account is created directly via the container CLI:

```bash
docker exec -it stratum-app-${TENANT_ORG}-overleaf /bin/bash -c \
  "cd /overleaf/services/web && bin/grunt user:create-admin --email=admin@yourdomain.com"
```

The command generates a one-time activation URL:
```text
Admin user created.
Please visit the following URL to set a password:
https://latex.yourdomain.com/user/activate?token=...
```

Open this link in your browser to complete account creation and set your master administrator password.

### 6.2 Managing User Registrations

- **Self-Registration:** Controlled via `OVERLEAF_ALLOW_PUBLIC_ACCESS`. In production, this is set to `false` by default to ensure only invited researchers and engineers can access the studio.
- **Inviting Users:** Administrators can send project invites from the Overleaf UI or invite team members to the instance.

### 6.3 Backup, Persistence & Data Extraction

All persistent document source code, project uploads, and Git revision trees are saved outside the application code repository into the tenant's centralized storage directory:
- Host path: `/opt/${TENANT_ORG}/containered/overleaf` (configured via `OVERLEAF_DATA_DIR=../containered/overleaf` in `.env`)
- Container target: `/var/lib/overleaf`

This architectural separation keeps the git repository lightweight while grouping the persistence of all tenant services together:
```text
/opt/SGPT/                          <-- Tenant Island root
├── overleaf-stratum/               <-- Application source code & orchestration
│   ├── .env
│   └── docker-compose.yml
├── other-workloads/                <-- (e.g., laravel-stratum)
└── containered/                    <-- Centralized persistent volumes
    ├── overleaf/                   <-- Overleaf documents and git revision packs
    └── other-services/             <-- Shared tenant storage pool
```

#### Instant Inspection & Audit
Inspect raw project directories, revision packs, and uploads directly from the host filesystem without entering containers:
```bash
ls -lh /opt/SGPT/containered/overleaf/data/
```

#### Direct Host Extraction & Backups
Create hot or offline archive snapshots directly on the host:
```bash
# Snapshot Overleaf persistent documents:
tar -czf /opt/SGPT/backups/overleaf_data_$(date +%Y%m%d_%H%M%S).tar.gz -C /opt/SGPT/containered/overleaf .

# Snapshot all tenant services in one unified archive:
tar -czf /opt/SGPT/backups/all_containered_$(date +%Y%m%d_%H%M%S).tar.gz -C /opt/SGPT/containered .
```

Database backups for MongoDB are managed via `stratum-cli`:
```bash
stratum db backup ${TENANT_ORG} overleaf --engine mongo
```

---

## 7. Security & Hardening Highlights

1. **Isolated Internal Network:** Neither `sharelatex` nor `redis` binds to host ports (`0.0.0.0` or `127.0.0.1`). Traffic can only enter via the dual-homed Organization Boundary Router.
2. **Volatile RAM Compilation & CIS Mount Hardening:** Compilation occurs within an in-memory `tmpfs` RAM disk mounted at `/tmp` hardened with `nosuid,nodev,exec`, and `/var/run` mounted with `nosuid,nodev,noexec` per CIS Docker Benchmark 5.1.
3. **Privilege Reduction:** Runs with `no-new-privileges: true` and drops all Linux capabilities (`cap_drop: ALL`), whitelisting only minimal requirements (`CHOWN`, `DAC_OVERRIDE`, `FOWNER`, `SETGID`, `SETUID`, `NET_BIND_SERVICE`).
4. **TeX Engine Sandboxing & Restricted Shell Escape:** TeX Live runs with `openout_any = p` (paranoid path traversal lock) and `shell_escape = p` (partial/restricted whitelist), allowing only approved conversion tools (`pygmentize` for `minted`, `gnuplot`, `inkscape`, `bibtex`) while blocking arbitrary shell command execution.
5. **Password Reset Enumeration Defense:** When `OVERLEAF_DISABLE_PASSWORD_RESET=true` is set, container-internal Nginx intercepts `/user/password/reset` across all trailing-slash variants with an immediate `302 Redirect` to `/login`, mitigating automated user enumeration attacks.
6. **Sovereign Redis Hardening & OOM Protection:** Local Redis instance runs with `--maxmemory 200mb`, `--maxmemory-policy allkeys-lru`, and disables high-risk administrative commands (`CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`).
7. **TeX Capacity Scaling:** Custom `texmf.cnf` parameters (`main_memory = 12000000`, `extra_mem_bot = 12000000`, etc.) allow compilation of large academic dissertations and TikZ diagrams without buffer panics.

---

## 8. Author & Ownership

**Stratum-Overleaf** was architected and packaged by **Sandra Gabriela Puerto Torres** and is the intellectual property of the author and all her associated brands (including **Isora Cloud Group**).

* **Architecture & Packaging:** Sandra Gabriela Puerto Torres / Isora Cloud Group
* **Websites:** [https://stratum.isora.com.co](https://stratum.isora.com.co) · [https://sandrapuerto.com](https://sandrapuerto.com)
* **General Inquiries:** [contact@isora.com.co](mailto:contact@isora.com.co)
* **Security Operations:** [security@isora.com.co](mailto:security@isora.com.co)
* **Legal & IP:** [legal@isora.com.co](mailto:legal@isora.com.co)

---

## 9. License

This project is licensed under the **Functional Source License, Version 1.1, Apache 2.0 Change License (FSL-1.1-Apache-2.0)**. See the [LICENSE](LICENSE) file for details.
Upstream Overleaf Community Edition remains licensed under the GNU Affero General Public License v3.0 (AGPL-3.0).

---

## 10. Legal Disclaimer, Third-Party Safe Harbor & Trademarks

> **IMPORTANT LEGAL NOTICE / AVISO LEGAL:**  
> **No Guarantee of Outcome (Obligación de medio, no de resultado):**  
> This orchestration wrapper, Dockerfile, and configuration suite are provided on an **"AS IS"** basis, without warranties of any kind, whether express, implied, statutory, or otherwise, including but not limited to the implied warranties of merchantability, fitness for a particular purpose, title, security, or non-infringement.
>
> Hardening configurations (such as restricted shell escapes, capability drops, and isolated Docker bridge networks) reduce exposure to arbitrary macro execution and network attacks, but do **NOT** guarantee complete immunity against unknown TeX compiler vulnerabilities, zero-days, or container breakout techniques. Deploying operators remain exclusively responsible for inspecting compiled LaTeX documents, regulating user access, and maintaining host system security.

### Upstream Software & Third-Party Safe Harbor

* **Overleaf Community Edition (ShareLaTeX):** Stratum provides an infrastructure packaging and orchestration harness for Overleaf Community Edition. Stratum is not affiliated with, endorsed by, or certified by Digital Science or the official Overleaf team. Overleaf Community Edition application code is independently licensed under the **GNU Affero General Public License v3.0 (AGPL-3.0)**.
* **TeX Live & CTAN Packages:** TeX Live and CTAN packages included in the container build are distributed under their respective free and open-source licenses (LPPL, GPL, BSD, etc.).

### Trademarks & Nominative Fair Use

**Overleaf®** is a registered trademark of Digital Science / Overleaf. **Docker®**, **Redis®**, **MongoDB®**, **Nginx®**, and **Linux®** are registered trademarks of their respective holders. All trademarks are used purely for nominative reference and compatibility descriptions under fair use.
