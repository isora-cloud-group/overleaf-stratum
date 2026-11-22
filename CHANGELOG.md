# Changelog — Stratum-Overleaf (Overleaf Community Edition Workload)

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [3.2.0] - 2026-11-22 *(Stratum Suite v3.0.0 Alignment)*

### Added
- **Honest 4-Scenario Explicit Compose Matrix:** Replaced unprofiled `sharelatex` with explicit, mutually exclusive scenario profiles: `multi-org`, `multi-org-dedicated`, `unique-org-dedicated` (with `app-${APP_PROJECT:-overleaf}` alias on `stratum_applications`), and `standalone` (bound strictly to `127.0.0.1:${APP_LOCAL_PORT:-8080}:80`).
- **Private `app_internal` Network (`internal: true`, IPv6 disabled):** Confines dedicated `mongo:8.0` (`rs0` + `--keyFile`), `mongo-init` (`HOME: /tmp`), and `valkey:8.1-alpine` (`--aclfile`) strictly away from `tenant_network` and `stratum_applications` in `*-dedicated` and `standalone` modes.
- **Optional Outbound Override (`docker-compose.outbound.yml`):** Disabled by default; attaches `stratum_outbound` solely to production `sharelatex-*` web containers when external SMTP relay egress is required.
- **Uniform Tier 3 `.env.example` Contract:** Standardized `APP_PROJECT=overleaf`, `DB_*`/`MONGO_*`, `CACHE_*`, `STRATUM_CACHE_IMAGE`, `STRATUM_CACHE_VERSION`, `SHARELATEX_VERSION=5.5.0`, `OVERLEAF_IMAGE=stratum-overleaf`, `OVERLEAF_IMAGE_TAG=3.2.0`, and `MONGO_VERSION=8.0` (zero `:latest` tags).
- **Supply Chain, Governance & CI:** Added `.dockerignore`, `.gitattributes`, `renovate.json`, `THIRD-PARTY-NOTICES.md` (with **AGPL-3.0** and **SSPL v1** `[LEGAL-REVIEW-REQUIRED]` notices), and replaced `validate-compose.yml` with `.github/workflows/ci.yml` (`actionlint`, `hadolint`, `gitleaks`, `trivy`, 4-profile + outbound matrix, contract audits, and live `mongo:8.0` + `valkey:8.1-alpine` smoke test).

### Changed
- **Cache Migration from Redis to Valkey 8.1 (`valkey/valkey:8.1-alpine`):** Replaced legacy `redis:7-alpine` with BSD-3-Clause Valkey 8.1 running non-root (`user: "999:1000"`), `read_only: true`, `--aclfile /tmp/users.acl` (`chmod 600`) disabling administrative commands (`ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, `SLAVEOF`), `--maxmemory-policy allkeys-lru`, and `REDISCLI_AUTH` healthcheck.
- **Hardened MongoDB 8.0 Dedicated Bootstrap:** Replaced unauthenticated `mongo:7.0` + `./data/mongo` host bind with named volumes (`mongo_data`, `mongo_config`), `--replSet rs0 --keyFile /data/configdb/mongo-keyfile`, `read_only: true`, `cap_drop: [ALL]` + minimal entrypoint caps, `no-new-privileges:true`, and `mongo-init` initializing `rs0` (`host: "mongo:27017"`) and provisioning scoped `readWrite` app credentials via `stdin`.
- **Documentation & Audit Sync:** Updated `README.md`, `AUDIT.md`, `docs/MANUAL_DE_USO.md`, `SECURITY.md`, `CLAUDE.md`, and `.cursorrules` to Stratum v3.0.0 / Overleaf v3.2.0 standards, fixing legacy `stratum-cli` command references, phantom env vars, Zero Public Ports terminology, and Shared Responsibility disclaimers.

### Security
- **`CON-08` Remediation:** Changed `ENABLE_SHELL_ESCAPE` default to `"false"` in `docker-compose.yml` and `.env.example`; pinned `ARG SHARELATEX_VERSION=5.5.0` in `Dockerfile`; set `shell_escape = 0` in `texmf.cnf`; removed `gnuplot` and `inkscape` from `shell_escape_commands`; retained ImageMagick `PDF/EPS/PS/XPS` restrictions; removed `tlmgr --verify-repo=none`; added `HEALTHCHECK` and `init: true` on `sharelatex-*`; percent-encoded MongoDB URI passwords safely in entrypoint.

---

## [3.1.0] - 2026-10-24

### Added
- Ultra-Full TeX Live scheme-full containerized environment with 4,500+ CTAN packages and Minted (Pygments) syntax highlighting.
- In-memory `tmpfs` RAM compilation workspace at `/tmp` hardened with `nosuid,nodev,exec`.
- Password reset enumeration defense (`OVERLEAF_DISABLE_PASSWORD_RESET=true`) intercepting `/user/password/reset` with 302 redirect.
- Sovereign dedicated Redis instance with 200MB memory cap and disabled administrative commands.
- International audit specification (`AUDIT.md`) with legal non-certification disclaimer.
- Apache-2.0 licensing for Stratum orchestration harness (with AGPL-3.0 Safe Harbor for Overleaf CE).

### Security
- Enforced `no-new-privileges: true` and dropped all capabilities (`cap_drop: ALL`).
- Enforced paranoid TeX path traversal lock (`openout_any = p`) and restricted shell escape whitelist (`shell_escape = p`).
- Bound services exclusively to isolated tenant internal network (`stratum_${TENANT_ORG}_internal`) with zero published host ports.
