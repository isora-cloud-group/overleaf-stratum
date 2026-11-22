# International Technical Audit & Compliance Specification

**Repository:** `stratum-overleaf` *(overleaf-stratum)*  
**Workload:** Overleaf Community Edition `5.5.0` (Collaborative LaTeX Studio)  
**System Architecture:** Stratum Sovereign Multi-Tenant Architecture (`v3.0.0`)  
**Architect & Copyright:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group  
**AI Engineering:** Google Antigravity AI · DeepSeek  
**Revision:** `3.2.0`  
**Status:** Production / Audit-Ready  
**Classification:** Public Technical Compliance & Security Specification  
**Applicable Frameworks:** ISO/IEC 27001:2022 | SOC 2 Type II | GDPR (EU 2016/679) | NIST SP 800-53 R5 | CIS Docker Benchmark v1.6  

> [!IMPORTANT]
> **LEGAL NOTICE & NON-CERTIFICATION DISCLAIMER:**  
> This specification documents technical controls and architectural patterns implemented in `stratum-overleaf` to support technical alignment assessments. **It does NOT constitute formal compliance certification, accreditation, or legal advice.** Regulatory compliance depends on host governance, operator access controls, and independent third-party audits. See [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for upstream **AGPL-3.0** (Overleaf CE) and **SSPL v1** (MongoDB) license notices.

---

## 1. Executive Summary & Authorization Boundary

`stratum-overleaf` operates under the **Stratum Architecture v3.0.0** principle of **«Aislamiento por diseño, no por disciplina»**, enforcing separation via **Linux kernel network namespaces (`internal: true`, `enable_ipv6: false`) and netfilter `DOCKER-USER` firewall chains** (never described as hardware/physical isolation) across **4 explicit Compose scenarios**:

1. **`multi-org`:** `sharelatex-multi-org` attaches solely to `stratum_${TENANT_ORG}_internal`, consuming central `stratum-core` MongoDB via L4 proxy (`stratum-database-nginx:27017`) and `stratum-org` sovereign Valkey 8.1 (`valkey:6379`).
2. **`multi-org-dedicated` *(Recommended for Multi-Org)*:** Dual-homed `sharelatex-multi-org-dedicated` bridges `stratum_${TENANT_ORG}_internal` and private `app_internal` (`internal: true`), isolating dedicated `mongo:8.0` (`rs0` + `--keyFile`) and `valkey:8.1-alpine` (`--aclfile`) inside `app_internal`.
3. **`unique-org-dedicated` *(Required & Recommended for Mono-Org)*:** Dual-homed `sharelatex-unique-org-dedicated` exposes alias `app-${APP_PROJECT:-overleaf}` on `stratum_applications` (`internal: true`, behind `stratum-apps-gatekeeper`) while keeping `mongo:8.0` and `valkey:8.1-alpine` strictly confined to `app_internal`.
4. **`standalone` *(Dev/Staging Only)*:** Self-contained stack inside `app_internal` (`internal: true`) publishing strictly `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` per ADR-0007 (**Zero Public Ports**: `0.0.0.0` / `::` prohibited).

Optional **`docker-compose.outbound.yml`** (disabled by default) attaches `stratum_outbound` (`enable_icc=false`, `DOCKER-USER` restricted) exclusively to production `sharelatex-*` web services when external SMTP relay egress is needed—never to `mongo`, `mongo-init`, `valkey`, or `standalone`.

```mermaid
graph TD
    subgraph "External Ingress & Core Gatekeeper"
        CF["Cloudflare Edge (7844 outbound tunnel)"] --> GW["stratum-org (multi-org) OR<br/>NPM + stratum-apps-gatekeeper (unique-org)"]
    end

    subgraph "Workload Boundary: app_internal (internal: true, IPv6 off)"
        GW -->|"stratum_<org>_internal OR stratum_applications"| APP["sharelatex (Overleaf 5.5.0)<br/>ENABLE_SHELL_ESCAPE=false | init: true | cap_drop: ALL"]
        APP -->|"valkey:6379 (ACL)"| VK["valkey:8.1-alpine<br/>user 999:1000 | read_only: true"]
        APP -->|"mongo:27017 (rs0 + keyFile)"| MG["mongo:8.0<br/>read_only: true | cap_drop: ALL"]
        APP -.->|"Host Storage (750 www-data)"| HOST["${OVERLEAF_DATA_DIR:-../containered/overleaf}"]
    end
```

---

## 2. International Regulatory & Compliance Mapping (With Scope Boundaries)

| Regulatory Standard | Control ID | Technical Implementation in `stratum-overleaf` | Scope / Shared Responsibility Note & Proof |
|---|---|---|---|
| **ISO/IEC 27001:2022** | **A.8.20** Network Security | **Zero Public Ports** (`0.0.0.0` / `::` prohibited). Production profiles declare zero `ports:`. Private `app_internal` sets `internal: true` and `enable_ipv6: false`. | `standalone` exception (`127.0.0.1`) audited by `stratum doctor`. `docker port <container>` returns empty in prod. |
| **ISO/IEC 27001:2022** | **A.8.24** Cryptographic Controls | Mandatory `OVERLEAF_SESSION_SECRET` & `OVERLEAF_INVITE_TOKEN_SECRET`, SCRAM-SHA-256 Mongo auth, and Mongo `rs0` `--keyFile` (`openssl rand -base64 756`, `0400`). | Passwords percent-encoded safely in entrypoint via `urllib.parse.quote` before `exec /sbin/my_init`. |
| **ISO/IEC 27001:2022** | **A.8.28** Secure Config & Build | `ENABLE_SHELL_ESCAPE=false` by default (`CON-08`), `shell_escape = 0`, `gnuplot` removed, ImageMagick `PDF/EPS/PS/XPS` restricted, `.dockerignore` blocks `.env`/`AUDITORIA.md`, pinned `5.5.0`/`8.0`/`8.1-alpine` (no `:latest`). | Verified via CI `security-audit` job and `hadolint`. |
| **SOC 2 Type II** | **CC6.1** Logical Access Controls | `OVERLEAF_ALLOW_PUBLIC_ACCESS=false`; `/user/password/reset` returns `302 /login` (`OVERLEAF_DISABLE_PASSWORD_RESET=true`); scoped `readWrite` DB roles (`<org>_overleaf`); Valkey `--aclfile /tmp/users.acl` (`0600`) blocks `ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, `SLAVEOF`. | Verified via `REDISCLI_AUTH` probe returning `NOPERM` on `CONFIG GET`. |
| **SOC 2 Type II** | **CC6.6** Boundary Protection | `cap_drop: ALL`, `no-new-privileges:true`, `init: true`. `mongo` and `valkey` confined exclusively to `app_internal` (never on `stratum_dmz` or `stratum_applications`). | Multi-client tenant separation applies strictly to `multi-org*`; `unique-org-dedicated` is single-organization (internal segregation rests on app auth & DB roles). |
| **SOC 2 Type II** | **CC7.2** System Monitoring | Structured JSON logs (`max-size: 10m`, `max-file: 3`, `compress: true`) and loopback healthchecks on `:80`, `:27017`, `:6379`. | `docker inspect --format '{{.HostConfig.LogConfig}}'` |
| **GDPR (EU 2016/679)** | **Art. 25 & 32** Protection by Design | Isolated per-tenant storage (`OVERLEAF_DATA_DIR`, `750`, `www-data:www-data`), RAM `tmpfs` `/tmp` (`nosuid,nodev,exec`), and volatile Valkey (`--save "" --appendonly no`). | Atomic multi-org deletion supported via `stratum org delete` / `stratum db drop`. |
| **CIS Docker Benchmark** | **4.1, 5.1 & 5.x** Runtime Hardening | `no-new-privileges:true`, `cap_drop: ALL`, cgroups v2 (`pids: 1000` on `sharelatex`, `150` on `mongo`, `50` on `valkey`), `read_only: true` on `mongo`, `mongo-init`, and `valkey` (`999:1000`). | `sharelatex` supervisor (`/sbin/my_init`) runs as root internally with 6 minimal caps; `valkey` runs strictly non-root (`999:1000`). |

---

## 3. Threat Modeling & STRIDE Matrix (Honest Assessment)

| Threat Category | Potential Attack Vector | Mitigating Control in `stratum-overleaf` | Residual Risk Level |
|---|---|---|---|
| **Spoofing (S)** | Forged reverse-proxy headers (`X-Forwarded-*`, `X-Stratum-Upstream`) | `OVERLEAF_BEHIND_PROXY=true` trusts immediate internal proxy (`nginx-org-boundary` or `stratum-apps-gatekeeper`), which strips/overwrites routing headers and enforces subnet allowlists. | Negligible |
| **Tampering (T)** | Malicious LaTeX macro or ImageMagick EPS/PS payload executing shell commands | `ENABLE_SHELL_ESCAPE=false` by default (`CON-08`), `shell_escape = 0` & `openout_any = p` in `texmf.cnf` (`gnuplot` and `inkscape` removed from `shell_escape_commands`), ImageMagick `PDF/EPS/PS/XPS` coder restrictions retained, `cap_drop: ALL`, `no-new-privileges:true`, and private `app_internal` (`internal: true`) confinement in `*-dedicated` profiles. | Medium-Low (Sandboxed; increases to High if operator opts into `ENABLE_SHELL_ESCAPE=true`) |
| **Repudiation (R)** | Malicious user compiles harmful binaries without audit trail | Container stdout/stderr `json-file` logging with rotation and MongoDB operation history. | Negligible |
| **Information Disclosure (I)** | User enumeration or credential leak via `ps` / Docker build context | `OVERLEAF_DISABLE_PASSWORD_RESET=true` redirects `/user/password/reset` -> `/login`; Valkey uses `--aclfile /tmp/users.acl` (no `--requirepass` in `argv`); `mongo-init` authenticates via `stdin` + `process.env`; `.dockerignore` excludes `.env*` & `AUDITORIA.md`. | Negligible |
| **Denial of Service (D)** | LaTeX fork-bomb or memory exhaustion | Cgroups limits: `pids: ${OVERLEAF_PIDS_LIMIT:-1000}`, `memory: ${OVERLEAF_MEM_LIMIT:-4G}`, `tmpfs /tmp` `${OVERLEAF_TMPFS_SIZE:-2048m}`, Valkey `maxmemory: ${CACHE_MAXMEMORY:-256mb}` (`allkeys-lru`). | Low (Contained) |
| **Elevation of Privilege (E)** | SUID escalation or lateral engine compromise from LaTeX job | `no-new-privileges:true`, `cap_drop: ALL` (6 minimal caps on `sharelatex`), `init: true`, and `*-dedicated` isolation of `mongo`/`valkey` inside `app_internal`. Note: `sharelatex` supervisor runs internally as root (`www-data` owns `/var/lib/overleaf`), while `valkey` runs non-root (`999:1000`, `read_only: true`). | Low-Medium (`ENABLE_SHELL_ESCAPE=true` must be restricted to trusted users) |

---

## 4. Cryptographic Asset Inventory

| Token Identifier | Cryptographic Function | Minimum Entropy | Storage & Handling | Rotation Mechanism |
|---|---|---|---|---|
| `OVERLEAF_SESSION_SECRET` | Signs Express session cookies (HMAC-SHA256) | 256 bits (`stratum secret -l 32`) | Host `.env` (`0600`) | Rotate `.env` & recreate `sharelatex` |
| `OVERLEAF_INVITE_TOKEN_SECRET` | Signs invite tokens & verification links | 256 bits (`stratum secret -l 32`) | Host `.env` (`0600`) | Rotate `.env` & recreate `sharelatex` |
| `CACHE_PASSWORD` | Authenticates Valkey 8.1 `--aclfile` (`default` user) | 192+ bits | Host `.env` (`0600`), written to `/tmp/users.acl` (`0600`) | Rotate `.env` & restart `valkey` + `sharelatex` |
| `DB_PASSWORD` / `MONGO_APP_PASSWORD` | Scoped `<org>_overleaf` `readWrite` credential | 256 bits (SCRAM-SHA-256) | Host `.env` (`0600`), URI percent-encoded in entrypoint | `stratum db rotate-password <org> overleaf -e mongo` (in `multi-org`) or restart `mongo-init` |
| `MONGO_ROOT_PASSWORD` | Dedicated `mongo:8.0` root admin (`*-dedicated` / `standalone`) | 256 bits (SCRAM-SHA-256) | Host `.env` (`0600`), consumed via `process.env` | Update via `mongosh` & `.env` |

---

## 5. Two-Minute Auditor Verification Runbook

```bash
# 1. Verify Zero Public Ports (must return empty in production; 127.0.0.1 only in standalone)
docker compose --env-file .env.example --profile unique-org-dedicated ps --format "table {{.Service}}\t{{.Ports}}"

# 2. Verify private app_internal enforces internal: true and IPv6 disabled
docker network inspect stratum-tenant-overleaf_internal --format 'Internal={{.Internal}} EnableIPv6={{.EnableIPv6}}'
# Expected: Internal=true EnableIPv6=false

# 3. Verify Valkey 8.1 non-root user, read_only rootfs, and disabled administrative commands
docker inspect stratum-app-tenant-overleaf-valkey --format 'User={{.Config.User}} ReadonlyRootfs={{.HostConfig.ReadonlyRootfs}} CapDrop={{.HostConfig.CapDrop}}'
# Expected: User=999:1000 ReadonlyRootfs=true CapDrop=[ALL]
docker exec stratum-app-tenant-overleaf-valkey sh -c 'REDISCLI_AUTH="$VALKEY_PASSWORD" valkey-cli CONFIG GET maxmemory'
# Expected: NOPERM User default has no permissions to run the 'config|get' command

# 4. Verify MongoDB 8.0 read_only rootfs & SecurityOpt
docker inspect stratum-app-tenant-overleaf-mongo --format 'ReadonlyRootfs={{.HostConfig.ReadonlyRootfs}} SecurityOpt={{.HostConfig.SecurityOpt}}'
# Expected: ReadonlyRootfs=true SecurityOpt=[no-new-privileges:true]

# 5. Verify ENABLE_SHELL_ESCAPE defaults to false and password reset returns 302
docker compose --env-file .env.example --profile unique-org-dedicated config | grep ENABLE_SHELL_ESCAPE
# Expected: ENABLE_SHELL_ESCAPE: "false"

# 6. Run platform-wide Stratum diagnostics
stratum doctor --live-probes
```

---

## 6. Document Control & Notices

| Field | Value |
|---|---|
| Repository | `stratum-overleaf` *(overleaf-stratum)* |
| Copyright & Architect | Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group |
| AI Engineering | Google Antigravity AI · DeepSeek |
| Revision | `3.2.0` (`Stratum Core v3.0.0`) |
| License | Apache-2.0 (see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md) for AGPL-3.0 / SSPL v1) |

All referenced trademarks (**ISO®**, **SOC 2®**, **NIST®**, **Overleaf®**, **Docker®**, **Valkey™**, **Redis®** [nominative RESP wire-protocol compatibility], **MongoDB®**, **Nginx®**, **Cloudflare®**) belong to their respective owners and are used strictly for nominative identification.
