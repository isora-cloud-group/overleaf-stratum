# International Technical Audit & Compliance Specification

**Repository:** `stratum-apps / overleaf`  
**Workload:** Overleaf Community Edition (Collaborative LaTeX Studio)  
**System Architecture:** Stratum-Core Multi-Tenant Sovereign Island System  
**Maintainer & Architect:** Sandra Gabriela Puerto Torres  
**Revision:** 3.1.0  
**Status:** Production / Audit-Ready  
**Classification:** Public Technical Compliance & Security Specification  
**Applicable Frameworks:** ISO/IEC 27001:2022 | SOC 2 Type II | GDPR (EU 2016/679) | NIST SP 800-53 R5 | CIS Docker Benchmark v1.6  

> [!IMPORTANT]
> **LEGAL NOTICE & NON-CERTIFICATION DISCLAIMER:**  
> This specification outlines technical controls and architectural patterns implemented in this workload to assist operators with technical alignment during internal or third-party audits. **This document does NOT constitute a formal compliance certificate, guarantee of accreditation, or attestation of conformity** by any certification body. Adherence to standards (such as ISO/IEC 27001, SOC 2, or GDPR) depends on organization-wide governance, operator policies, physical security, and independent auditing beyond the scope of configuration manifests. The author and maintainers disclaim all liability regarding compliance outcomes, regulatory sanctions, or security breaches.

---

## 1. Executive Summary & Authorization Boundary

This specification provides the technical controls, architecture evidence, and compliance mappings required for an independent audit of the **Stratum Overleaf** consumer workload by international regulatory bodies, government authorities, enterprise procurement auditors, and independent security assessors.

The workload executes as a sovereign, pure-consumer containerized service adhering strictly to the **Stratum-Core Principle of Isolation by Design, Not by Discipline**. It exposes no ports on physical host network interfaces, relies on tenant-scoped host persistence, and isolates untrusted LaTeX compiler execution through layered Linux kernel sandboxing.

```mermaid
graph TD
    subgraph "External Boundary (Ingress & TLS 1.3)"
        CF["Cloudflare Edge (WAF & DDoS Mitigation)"] --> NPM["Boundary Proxy (Nginx Proxy Manager)"]
        NPM --> ORG_PROXY["Organization Ingress Router (Nginx)"]
    end

    subgraph "Tenant Island Boundary: /opt/${TENANT_ORG}/"
        ORG_PROXY -->|"Internal Network: stratum_${TENANT_ORG}_internal"| APP["Overleaf Studio Container (sharelatex)"]
        APP -->|"Loopback In-Memory Cache"| REDIS["Sovereign In-Memory Engine (redis)"]
        APP -.->|"Direct Host Storage Mount"| HOST_STORAGE["Host Path: /opt/${TENANT_ORG}/containered/overleaf"]
    end

    subgraph "Platform Persistence Core"
        APP -->|"L4 Stream Proxy (:27017)"| MONGO["Tenant-Scoped Database (MongoDB Replica Set)"]
    end
```

### Authorization Boundary Definition (NIST SP 800-37 / 800-53)
* **Compute Boundary:** Strictly bounded by Docker container boundaries with dropped capabilities and process ceilings.
* **Network Boundary:** Isolated internal Docker bridge (`stratum_${TENANT_ORG}_internal`, `internal: true`). No direct ingress from WAN; all traffic terminates at organization boundary proxies.
* **Storage Boundary:** Strictly confined to `/opt/${TENANT_ORG}/containered/overleaf` on the host. No data is stored inside git repositories or shared system volumes.

---

## 2. International Regulatory & Compliance Mapping

The operational configuration of `stratum-apps/overleaf` has been cross-referenced against major international standards:

| Regulatory Standard | Control ID | Technical Implementation in Stratum Overleaf | Verification Command & Proof |
|---|---|---|---|
| **ISO/IEC 27001:2022** | **A.8.20** Network Security | Zero ports published to physical host (`0.0.0.0` or `127.0.0.1`). Exclusively attached to isolated tenant internal bridge network (`stratum_${TENANT_ORG}_internal`). | `docker port <container_id>` returns empty |
| **ISO/IEC 27001:2022** | **A.8.24** Cryptographic Controls | Mandatory high-entropy session signing (`OVERLEAF_SESSION_SECRET` >= 256 bits) and invitation token signing (`OVERLEAF_INVITE_TOKEN_SECRET`). | Verified in `.env` and `docker-compose.yml` |
| **ISO/IEC 27001:2022** | **A.8.28** Secure Coding & Config | Ephemeral compilation in RAM (`tmpfs /tmp`) with strict execution caps. Unset legacy environment variables on bootstrap. | Verified in entrypoint execution |
| **SOC 2 Type II** | **CC6.1** Logical Access Controls | Public user registration disabled by default (`OVERLEAF_ALLOW_PUBLIC_ACCESS=false`). User enumeration mitigated via Nginx password reset intercept (`OVERLEAF_DISABLE_PASSWORD_RESET=true`). | HTTP POST to `/user/password/reset` returns 302 redirect to `/login` |
| **SOC 2 Type II** | **CC6.6** Boundary Protection | Linux capabilities dropped (`cap_drop: ALL`). Retains strictly bounded primitives (`CHOWN`, `DAC_OVERRIDE`, `FOWNER`, `SETGID`, `SETUID`, `NET_BIND_SERVICE`). `no-new-privileges: true` active. | `docker inspect --format '{{.HostConfig.CapDrop}}'` |
| **SOC 2 Type II** | **CC7.2** System Monitoring | Structured JSON log drivers with strict file rotation policies (`max-size: 10m`, `max-file: 3`). Healthcheck probes on decoupled loopback ports. | `docker inspect --format '{{.HostConfig.LogConfig}}'` |
| **GDPR (EU 2016/679)** | **Art. 25** Data Protection by Design | Single-tenant co-located persistence under `/opt/${TENANT_ORG}/containered/overleaf`. Strict filesystem permissions (`750`, `www-data:www-data`). No cross-tenant storage co-mingling. | Host directory audit via `ls -ld` |
| **GDPR (EU 2016/679)** | **Art. 32** Security of Processing | Volatile build artifacts diverted to RAM tmpfs, leaving zero cryptographic fragments or temporary documents on host disk after compilation. | RAM mount verification via `df -h /tmp` |
| **NIST SP 800-53 R5** | **AC-3** Access Enforcement | Microsegmentation at Docker bridge layer. Redis strictly bound to tenant bridge with password authentication (`REDIS_PASSWORD`). Redis root filesystem is `read_only: true`. | Verified in Compose declaration |
| **NIST SP 800-53 R5** | **SC-7** Boundary Protection | Workload cannot initiate outbound connections to WAN unless explicitly routed through the organization gateway. | Host firewall & bridge inspection |
| **CIS Docker Benchmark** | **4.1 & 5.1** General Hardening | Container processes do not acquire new privileges (`no-new-privileges: true`). PID ceiling enforced (`pids_limit: 1000`). | `docker inspect --format '{{.HostConfig.SecurityOpt}}'` |

---

## 3. Threat Modeling & STRIDE Matrix

| Threat Category | Potential Attack Vector | Mitigating Control in Stratum Overleaf | Residual Risk Level |
|---|---|---|---|
| **Spoofing (S)** | Forged reverse proxy IP headers to bypass trust limits | `OVERLEAF_BEHIND_PROXY=true` dynamically validates immediate upstream boundary proxy on internal network without hardcoding fragile IPAM CIDRs. | Negligible |
| **Tampering (T)** | Malicious LaTeX macro or ImageMagick EPS/PS payload executing shell commands | `ENABLE_SHELL_ESCAPE=false` by default (`CON-08`), `shell_escape = 0` & `openout_any = p` in `texmf.cnf` (`gnuplot` and `inkscape` removed from `shell_escape_commands`), ImageMagick `PDF/EPS/PS/XPS` coder restrictions retained, `cap_drop: ALL`, `no-new-privileges:true`, and private `app_internal` (`internal: true`) confinement in `*-dedicated` profiles. | Medium-Low (Sandboxed; increases to High if operator opts into `ENABLE_SHELL_ESCAPE=true`) |
| **Repudiation (R)** | Malicious user compiles harmful binaries without audit trail | Standardized container stdout/stderr logging via Docker `json-file` driver. User project operations tracked in tenant MongoDB change streams. | Negligible |
| **Information Disclosure (I)** | Unauthenticated enumeration of registered researchers | `OVERLEAF_DISABLE_PASSWORD_RESET=true` intercepts and redirects `/user/password/reset` to `/login`, eliminating timing-based username brute-forcing. | Negligible |
| **Denial of Service (D)** | LaTeX fork-bomb or massive image memory exhaustion | Kernel limits: `pids: ${OVERLEAF_PIDS_LIMIT:-1000}`, `memory: ${OVERLEAF_MEM_LIMIT:-4G}`, `OVERLEAF_TMPFS_SIZE: ${OVERLEAF_TMPFS_SIZE:-2048m}`, and Valkey `maxmemory: ${CACHE_MAXMEMORY:-256mb}` with `allkeys-lru`. | Low (Contained) |
| **Elevation of Privilege (E)** | Exploiting SUID binary or container runtime from LaTeX compile job | `security_opt: [no-new-privileges:true]`, `cap_drop: ALL` (retaining only 6 capabilities required by `/sbin/my_init` and Nginx `:80`), and `init: true` zombie reaping. Note: `sharelatex` supervisor runs internally as root (`www-data` owns `/var/lib/overleaf`), while `valkey` runs strictly non-root (`999:1000`, `read_only: true`) and `mongo`/`mongo-init` enforce `read_only: true` inside `app_internal`. | Low-Medium (Operator must treat `ENABLE_SHELL_ESCAPE=true` as trusted-user-only) |

---

## 4. Cryptographic Asset Inventory

| Token Identifier | Cryptographic Function | Minimum Required Entropy | Storage Location | Key Lifecycle & Rotation |
|---|---|---|---|---|
| `OVERLEAF_SESSION_SECRET` | Signs Express web session cookies via HMAC-SHA256 | 256 bits (32 bytes base64) | Host `.env` (`chmod 600`) | Update `.env` & restart container (invalidates existing sessions) |
| `OVERLEAF_INVITE_TOKEN_SECRET` | Signs researcher invite links and auth tokens | 256 bits (32 bytes base64) | Host `.env` (`chmod 600`) | Update `.env` & restart container |
| `REDIS_PASSWORD` | Authenticates internal pub/sub and mutex cache | 192 bits (24+ alphanumeric chars) | Host `.env` (`chmod 600`) | Update `.env` & restart Compose stack |
| `MONGO_APP_PASSWORD` | Authenticates against scoped tenant database namespace | 256 bits (SCRAM-SHA-256) | Host `.env` (`chmod 600`) | Managed centrally via `stratum db update-password` |

---

## 5. Data Sovereignty & Lifecycle Flow

```mermaid
sequenceDiagram
    autonumber
    actor User as "Authenticated Researcher"
    participant Edge as "Organization Boundary Proxy"
    participant App as "Overleaf Container (Node.js)"
    participant Tmpfs as "RAM Compile Space (/tmp)"
    participant Disk as "Host Storage (/opt/${TENANT_ORG}/containered)"
    participant DB as "Platform MongoDB"

    User->>Edge: HTTPS Request (TLS 1.3)
    Edge->>App: Internal HTTP Forward (stratum_${TENANT_ORG}_internal)
    App->>DB: Query project document tree (SCRAM-SHA-256)
    DB-->>App: Return project metadata
    App->>Disk: Read raw source .tex files & image assets
    App->>Tmpfs: Mount RAM scratchpad & trigger pdflatex
    Tmpfs-->>App: Emit compiled PDF (Zero SSD wear)
    App->>Disk: Persist git revision pack & updated project tree
    App-->>User: Stream compiled PDF preview
```

### Data State Classification
1. **Data in Transit:** Secured via TLS 1.3 at external boundary. Internal tenant bridge network is isolated and logically partitioned by Linux network namespaces.
2. **Data in Memory:** Volatile build workspace resides in RAM tmpfs (`mode=1777,exec`). All compile artifacts evaporate on container teardown or reboot.
3. **Data at Rest:** All persistent assets reside strictly within the tenant's sovereign directory (`/opt/${TENANT_ORG}/containered/overleaf`). No customer data is written to root host filesystems or git repositories.

---

## 6. Business Continuity & Disaster Recovery (BC/DR)

* **Recovery Point Objective (RPO):** < 1 Hour (achieved via periodic hourly host tar snapshots or rsync).
* **Recovery Time Objective (RTO):** < 15 Minutes (achieved via declarative Docker Compose reconstitution on any Linux host).

### Backup Snapshot Verification Runbook
```bash
# 1. Capture point-in-time snapshot of document repository
tar -czf /opt/SGPT/backups/overleaf_$(date +%Y%m%d_%H%M%S).tar.gz -C /opt/SGPT/containered/overleaf .

# 2. Verify archive integrity
tar -tzf /opt/SGPT/backups/overleaf_*.tar.gz > /dev/null && echo "Archive Verified"
```

---

## 7. Two-Minute Auditor Verification Runbook

An external auditor can execute the following verification steps on the host to validate all security and compliance claims:

```bash
# 1. Verify ZERO host interfaces are bound to ports (Must return NO 0.0.0.0 or 127.0.0.1 for overleaf)
docker compose ps --format "table {{.Service}}\t{{.Ports}}"

# 2. Verify Linux Kernel capabilities are dropped
docker inspect stratum-app-tenant-overleaf --format 'CapDrop: {{.HostConfig.CapDrop}}'
# Expected Output: CapDrop: [ALL]

# 3. Verify No New Privileges is active
docker inspect stratum-app-tenant-overleaf --format 'SecurityOpt: {{.HostConfig.SecurityOpt}}'
# Expected Output: SecurityOpt: [no-new-privileges:true]

# 4. Verify RAM tmpfs is mounted for LaTeX builds
docker inspect stratum-app-tenant-overleaf --format 'Tmpfs: {{range $k, $v := .HostConfig.Tmpfs}}{{$k}} ({{$v}}) {{end}}'
# Expected Output: /tmp (size=2048m,mode=1777,exec) /var/run (size=16m,mode=0755)

# 5. Verify storage directory permissions on the host
ls -ld /opt/SGPT/containered/overleaf
# Expected Output: drwxr-x--- ... www-data www-data ...

# 6. Verify password reset route is blocked (Anti-enumeration)
docker exec stratum-app-tenant-overleaf curl -s -o /dev/null -w "%{http_code}" -X POST http://127.0.0.1:80/user/password/reset
# Expected Output: 302 (Redirects to /login)

# 7. Verify Redis root filesystem is read-only
docker inspect stratum-app-tenant-overleaf-redis --format 'ReadOnlyRootfs: {{.HostConfig.ReadonlyRootfs}}'
# Expected Output: ReadOnlyRootfs: true
```

---

## 8. Document Control & Sign-off

| Field | Value |
|---|---|
| Document Title | International Technical Audit & Compliance Specification |
| Repository | `stratum-apps / overleaf` |
| Author & Architect | Sandra Gabriela Puerto Torres |
| Revision | 3.1.0 |
| Target Audience | Information Security Officers (CISO), Compliance Auditors, Lead DevOps, Government Assessors |
| Classification | Public Technical Compliance Specification |

---

### Trademarks & Nominative Fair Use Notice

All trademarks, registered trademarks, service marks, and trade names referenced in this audit document (including **ISO®**, **SOC 2®**, **NIST®**, **Overleaf®**, **Docker®**, **Redis®**, **MongoDB®**, **Nginx®**, and **Cloudflare®**) belong exclusively to their respective owners. Their mention is strictly for technical classification, benchmark mapping, and nominative descriptive purposes.
