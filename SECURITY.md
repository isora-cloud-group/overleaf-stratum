# Security Policy

**Repository:** `stratum-overleaf` *(overleaf-stratum)*  
**Security Operations:** security@isora.com.co  
**General Contact:** contact@isora.com.co  
**Revision:** `3.2.0` *(Stratum Architecture v3.1.0)*  
**Status:** Production  

---

## 1. Supported Versions

Security updates are provided for the following active revisions:

| Component | Supported Revision | Status |
|---|---|---|
| `stratum-overleaf` (`sharelatex/sharelatex:5.5.0`) | `3.2.x` (`Stratum v3.1.0`) | :white_check_mark: Active / Supported |
| Platform Baseline | `3.1.x` / `3.2.x` | :white_check_mark: Supported |
| Older releases (Legacy unprofiled / Redis 7) | `< 3.2.0` | :x: Unsupported |

---

## 2. Reporting a Vulnerability

**Do not report security vulnerabilities through public GitHub issues, discussions, or any other public channel.**

Send vulnerability reports to **security@isora.com.co**, including:
1. **Type of vulnerability** (e.g., LaTeX compiler breakout, shell-escape bypass, network leakage, capability escalation, credential leak).
2. **Affected component** (`sharelatex-*`, `mongo`, `mongo-init`, `valkey`, `Dockerfile`, `docker-compose.yml`, `docker-compose.outbound.yml`).
3. **Affected revision** (e.g., `3.2.0`).
4. **Description, reproduction steps, and impact assessment**.

---

## 3. Response Timeline

*(Voluntary, non-binding targets only — community open-source project with no commercial SLA)*

| Stage | Target |
|---|---|
| Acknowledgment of receipt | Within 48 hours |
| Initial assessment and severity classification | Within 7 days |
| Remediation for critical issues | As soon as feasible |
| Remediation for high severity | Within 30 days |
| Remediation for medium severity | Within 90 days |
| Public disclosure | Coordinated with reporter post-release |

---

## 4. Disclosure Process

1. **Report received:** Reporter receives acknowledgment.
2. **Triage:** Issue reproduced and classified.
3. **Remediation:** Fix developed and verified in an isolated staging environment.
4. **Release:** Fix published as a new revision with updated changelog.
5. **Advisory:** Public disclosure issued with optional reporter credit.

---

## 5. Scope

### 5.1 In scope

- Misconfigurations in `docker-compose.yml`, `docker-compose.outbound.yml`, or `Dockerfile` permitting bypass of `ENABLE_SHELL_ESCAPE=false`, ImageMagick `PDF/EPS/PS/XPS` restrictions, or `.dockerignore` build-context exclusions.
- Network confinement leaks out of `app_internal` (`internal: true`) or `stratum_${TENANT_ORG}_internal`, or host port bindings on `0.0.0.0` / `::`.
- Weaknesses in Valkey 8.1 `--aclfile` (`healthcheck -@all +ping` isolation and disabled admin/dangerous commands + `KEYS`), MongoDB 8.0 `--keyFile` / `rs0` isolation, or credential exposure in container `argv`.
- Hardcoded secrets in version-controlled manifests.

### 5.2 Out of scope

- Upstream vulnerabilities in Overleaf CE (`sharelatex/sharelatex:5.5.0`), TeX Live/CTAN packages, MongoDB (`mongo:8.0`), or Valkey (`valkey/valkey:8.1-alpine`).
- RCE or data exposure caused by operators explicitly setting `ENABLE_SHELL_ESCAPE=true` or relaxing `policy.xml` for untrusted users.
- Intra-organization communication between workloads attached to `stratum_${TENANT_ORG}_internal` (governed by Shared Responsibility; engines themselves stay isolated inside `app_internal`).
- Denial-of-service requiring physical or root access to the host.

---

## 6. Safe Harbor

Good-faith security research adhering to responsible disclosure guidelines against deployments of `stratum-overleaf` is authorized.

---

## 7. Security Hardening Controls for Operators

1. **Zero Public Ports (`0.0.0.0` / `::` Prohibited):** Production `--profile isolated` publishes zero host ports. Only `--profile test` binds strictly to `127.0.0.1:${APP_LOCAL_PORT:-8080}:${APP_PORT:-80}` (ADR-0007).
2. **Linux Kernel Network Namespace Confinement:** `app_internal` enforces `internal: true` and `enable_ipv6: false`. `mongo`, `mongo-init`, and `valkey` live exclusively inside `app_internal`; `stratum_outbound` is detached by default (`docker-compose.outbound.yml`, applicable solely to `sharelatex-isolated`).
3. **TeX Shell-Escape Disabled by Default (`CON-08`):** `ENABLE_SHELL_ESCAPE` defaults to `"false"`, `texmf.cnf` sets `shell_escape = 0`, `gnuplot` and `inkscape` are excluded from `shell_escape_commands`, and ImageMagick keeps `PDF/EPS/PS/XPS` coders restricted.
4. **Valkey 8.1 ACLs & MongoDB 8.0 Hardening:** Valkey runs non-root (`999:1000`, `read_only: true`, `cap_drop: [ALL]`, `--aclfile /tmp/users.acl` `0600` with `user healthcheck -@all +ping` and disabled dangerous commands + `KEYS`); MongoDB 8.0 runs `read_only: true` with `--replSet rs0 --keyFile` and `no-new-privileges:true`.
5. **Resource Bounds & Strict Build Context:** `sharelatex-*` enforces `init: true`, `cap_drop: ALL` (6 minimal runtime caps), `no-new-privileges:true`, `memory: 4G`, `pids: 1000`, `tmpfs /tmp` (`nosuid,nodev,exec`), and `.dockerignore` excluding `.env*`, `.git`, `data/`, `AUDIT*.md`, `AUDITORIA*.md`, and `*.log`.

---

## 8. Document Control

| Field | Value |
|---|---|
| Repository | `stratum-overleaf` *(overleaf-stratum)* |
| Maintainer & Architect | Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group (`security@isora.com.co`) |
| AI Engineering | Google Antigravity AI · DeepSeek |
| Revision | `3.2.0` (`Stratum Core v3.1.0`) |
| License | Apache-2.0 (see [THIRD-PARTY-NOTICES.md](THIRD-PARTY-NOTICES.md)) |
| Classification | Public Security Policy |
