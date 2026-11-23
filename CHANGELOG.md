# Changelog — Stratum-Overleaf (Overleaf Community Edition Workload)

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

---

## [3.2.0] - 2026-11-22 *(Stratum Suite v3.0.0 Alignment)*

### Added
- **Explicit Two-Mode Compose Matrix (`isolated` & `test` Only — No `delegated`):** Replaced legacy scenario profiles (`multi-org`, `multi-org-dedicated`, `unique-org-dedicated`, `standalone`) with mutually exclusive `isolated` (single-org via `stratum-org` + `tunnel/` or multi-org) and `test` (`127.0.0.1:${APP_LOCAL_PORT:-8080}:${APP_PORT:-80}` loopback exception) profiles. `stratum-core/tests/validate_specs.py` rejects `delegated` on `stratum-overleaf`.
- **Private `app_internal` Network (`internal: true`, IPv6 disabled):** Confines dedicated `mongo:8.0` (`rs0` + `--keyFile`), `mongo-init` (`HOME: /tmp`), and `valkey:8.1-alpine` (`--aclfile`) strictly inside `app_internal`; `test` pairs `app_internal` with `test_local` (`enable_icc=false`, `APP_TEST_NETWORK`).
- **Optional Outbound Override (`docker-compose.outbound.yml`):** Disabled by default; attaches `stratum_outbound` solely to `sharelatex-isolated` (`profiles: [isolated]`) when external SMTP relay egress is required.
- **Uniform Tier 3 `.env.example` Contract (1:1 Parity):** Standardized `APP_PROJECT=overleaf`, `APP_PORT=80`, `DB_*`, `CACHE_*`, `VALKEY_HEALTHCHECK_PASSWORD`, `OVERLEAF_TEST_SECURE_COOKIE`, `STRATUM_CACHE_IMAGE`, `STRATUM_CACHE_VERSION`, `SHARELATEX_VERSION=5.5.0`, `OVERLEAF_IMAGE=stratum-overleaf`, `OVERLEAF_IMAGE_TAG=3.2.0`, and `MONGO_VERSION=8.0` (zero `:latest` tags).
- **Supply Chain, Governance & CI:** Added `.dockerignore` (blocking `.env*`, `AUDIT*.md`, `AUDITORIA*.md`), `.gitattributes`, `renovate.json`, `THIRD-PARTY-NOTICES.md` (with **AGPL-3.0** and **SSPL v1** `[LEGAL-REVIEW-REQUIRED]` notices), and `.github/workflows/ci.yml` (`actionlint`, `hadolint`, `gitleaks`, `trivy`, `isolated`/`test` + outbound matrix, contract audits, and live `mongo:8.0` + `valkey:8.1-alpine` smoke test).

### Changed
- **Cache Migration from Redis to Valkey 8.1 (`valkey/valkey:8.1-alpine`):** Replaced legacy `redis:7-alpine` with BSD-3-Clause Valkey 8.1 running non-root (`user: "999:1000"`), `read_only: true`, `--aclfile /tmp/users.acl` (`chmod 600`) with strict `user healthcheck on >$VALKEY_HEALTHCHECK_PASSWORD -@all +ping` rule ordering and password-authenticated `default` user disabling dangerous/admin commands (`ACL`, `CONFIG`, `MODULE`, `DEBUG`, `SHUTDOWN`, `SAVE`, `BGSAVE`, `BGREWRITEAOF`, `REPLICAOF`, `SLAVEOF`) and `KEYS`, `--maxmemory-policy allkeys-lru`, and `REDISCLI_AUTH` healthcheck.
- **Hardened MongoDB 8.0 Dedicated Bootstrap:** Replaced unauthenticated `mongo:7.0` + `./data/mongo` host bind with named volumes (`mongo_data`, `mongo_config`), `--replSet rs0 --keyFile /data/configdb/mongo-keyfile`, `read_only: true`, `cap_drop: [ALL]` + minimal entrypoint caps, `no-new-privileges:true`, and `mongo-init` initializing `rs0` (`host: "mongo:27017"`) and provisioning scoped `readWrite` app credentials via `stdin`.
- **Audit Consolidation & Documentation Sync:** Retired standalone `AUDIT.md` into `CHANGELOG.md` and `SECURITY.md` with `AUDIT*.md` / `AUDITORIA*.md` ignored in `.gitignore` and `.dockerignore`; updated `README.md`, `docs/MANUAL_DE_USO.md`, `SECURITY.md`, `CONTRIBUTING.md`, `THIRD-PARTY-NOTICES.md`, `CLAUDE.md`, and pointer `.cursorrules`.

### Security (Resolved Controls Consolidated from Retired `AUDIT.md`)
- **`CON-08` Compiler & Media Hardening:** Set `ENABLE_SHELL_ESCAPE=false` default in `docker-compose.yml` and `.env.example`; pinned `ARG SHARELATEX_VERSION=5.5.0` in `Dockerfile`; enforced `shell_escape = 0`, `openout_any = p`, and excluded `gnuplot`/`inkscape` from `shell_escape_commands` in `texmf.cnf`; retained ImageMagick `PDF/EPS/PS/XPS` restrictions; removed `tlmgr --verify-repo=none`; added `HEALTHCHECK` and `init: true` on `sharelatex-*`; percent-encoded MongoDB URI credentials via Python in container startup; redirected `/user/password/reset` -> `302 /login` via `OVERLEAF_DISABLE_PASSWORD_RESET=true`.
- **Zero Public Ports & Kernel Namespace Boundaries:** Prohibited `0.0.0.0`/`::` host binds; confined `mongo`, `mongo-init`, and `valkey` exclusively to `app_internal` (`internal: true`, `enable_ipv6: false`); restricted `test` publication strictly to `127.0.0.1:${APP_LOCAL_PORT:-8080}:${APP_PORT:-80}`.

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
