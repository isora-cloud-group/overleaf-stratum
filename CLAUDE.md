# CLAUDE.md — Stratum-Overleaf Guidelines & Architecture Directives

> **«Aislamiento por diseño, no por disciplina»** — *(“Isolation by design, not by discipline”)*

## Repository Overview
`stratum-overleaf` (`overleaf-stratum`) packages **Overleaf Community Edition (`sharelatex/sharelatex:5.5.0`)** with **TeX Live `scheme-full`** for the **Stratum Sovereign Multi-Tenant Architecture (`v3.0.0`)**. It enforces Linux kernel network namespace isolation (`internal: true`) and supports **4 explicit Compose scenarios** (`multi-org`, `multi-org-dedicated`, `unique-org-dedicated`, `standalone`) plus optional `docker-compose.outbound.yml` (disabled by default).

## Architectural Constraints (Strict Invariants)
1. **Explicit Compose Profiles (Zero Unprofiled Services):**
   - Every service in `docker-compose.yml` MUST declare `profiles:` (`multi-org`, `multi-org-dedicated`, `unique-org-dedicated`, `standalone`). Never introduce unprofiled services or legacy profile `all`.
   - Mono-org deployments MUST use `unique-org-dedicated` (alias `app-${APP_PROJECT:-overleaf}` on `stratum_applications`); standard `unique-org` without `app_internal` is intentionally unsupported due to MongoDB `rs0` + Valkey requirements and LaTeX compiler risk.
2. **Private `app_internal` Confinement & Dual-Homing:**
   - In `*-dedicated` and `standalone`, `mongo` (`mongo:8.0`, `--replSet rs0 --keyFile`), `mongo-init` (`HOME: /tmp`, `rs.initiate({_id: "rs0", members: [{_id: 0, host: "mongo:27017"}]})`), and `valkey` (`valkey/valkey:8.1-alpine`, `999:1000`, `read_only: true`, `--aclfile /tmp/users.acl`) MUST live **exclusively** inside `app_internal` (`internal: true`, `enable_ipv6: false`).
   - Only `sharelatex-*` attaches dual-homed in `*-dedicated` (`tenant_network` or `stratum_applications` + `app_internal`). External networks (`tenant_network`, `stratum_applications`, `stratum_outbound`) NEVER declare `internal: true`.
   - `docker-compose.outbound.yml` attaches `stratum_outbound` ONLY to production `sharelatex-*` web containers—never to `mongo`, `mongo-init`, `valkey`, or `standalone`.
3. **Zero Public Ports & Pinned Versions:**
   - Never bind `0.0.0.0` or `::`. Only `sharelatex-standalone` may publish `127.0.0.1:${APP_LOCAL_PORT:-8080}:80`.
   - Zero `:latest` tags anywhere (`SHARELATEX_VERSION=5.5.0`, `OVERLEAF_IMAGE_TAG=3.2.0`, `MONGO_VERSION=8.0`, `STRATUM_CACHE_VERSION=8.1-alpine`).
4. **Compiler & Build Hardening (`CON-08`):**
   - Keep `ENABLE_SHELL_ESCAPE: "${ENABLE_SHELL_ESCAPE:-false}"`, `shell_escape = 0`, `openout_any = p`, no `gnuplot`/`inkscape` in `shell_escape_commands`, ImageMagick `PDF/EPS/PS/XPS` restrictions intact, `.dockerignore` excluding `.env*`/`.git`/`data/`/`AUDITORIA.md`/`*.log`, `init: true`, and `tmpfs` `/tmp`.

## Validation Commands
```bash
# Always pass --env-file .env.example (never expose or rely on local .env in CI/tests):
for p in multi-org multi-org-dedicated unique-org-dedicated standalone; do
  docker compose --env-file .env.example --profile "$p" config --quiet
done
for p in multi-org multi-org-dedicated unique-org-dedicated; do
  docker compose --env-file .env.example -f docker-compose.yml -f docker-compose.outbound.yml --profile "$p" config --quiet
done
```

## Attribution & Legal
- **Author & Copyright:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group
- **AI Engineering:** Google Antigravity AI · DeepSeek
- **License:** Apache License, Version 2.0 (Apache-2.0) — see `THIRD-PARTY-NOTICES.md` for upstream **AGPL-3.0** (Overleaf CE) and **SSPL v1** (MongoDB) review notices, plus nominative **Redis®** trademark compatibility notes.
- **Revision:** `3.2.0` (`Stratum Core v3.0.0`)
