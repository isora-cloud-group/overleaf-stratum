# CLAUDE.md — Engineering Guide for `stratum-overleaf`

## Role & Overview
`stratum-overleaf` (`overleaf-stratum`) packages **Overleaf Community Edition (`sharelatex/sharelatex:5.5.0`)** with **TeX Live `scheme-full`** for the **Stratum Sovereign Multi-Tenant Architecture (`v3.1.0` suite / `v3.2.0` component)** under **Apache-2.0**.

## Mandatory Deployment Modes & Network Invariants (ONLY `isolated` & `test` — NO `delegated`)
1. **Strict Two-Mode Topology (`Decision #5`):**
   - `delegated` mode is intentionally omitted (`stratum-core/tests/validate_specs.py` enforces strictly `isolated` and `test`). Overleaf requires both a stateful **MongoDB Replica Set (`rs0`)** and **Valkey**, and its LaTeX compilation surface must stay coupled only to dedicated engines inside `app_internal` (`internal: true`).
   - **`isolated` (`--profile isolated`):** Production mode for both single-org (`stratum-org` + `tunnel/`) and multi-org deployments. Only `sharelatex-isolated` is dual-homed (`tenant_network` `stratum_${TENANT_ORG}_internal` with aliases `overleaf`, `app-${APP_PROJECT:-overleaf}`, `stratum-app-${APP_PROJECT:-overleaf}`, `stratum-workload` + private `app_internal` with `internal: true`, `enable_ipv6: false`). `TENANT_ORG` is required.
   - **`test` (`--profile test`):** Local dev/CI mode attaching `sharelatex-test` to `app_internal` + `test_local` (`enable_icc: "false"`), binding strictly to `127.0.0.1:${APP_LOCAL_PORT:-8080}:${APP_PORT:-80}` (**Zero Public Ports** loopback exception). Never bind `0.0.0.0` or `::`.
2. **Engine Confinement (`app_internal` Only):**
   - `mongo` (`mongo:8.0`, `--replSet rs0 --keyFile`), `mongo-init` (`HOME: /tmp`, `read_only: true`, `cap_drop: [ALL]`), and `valkey` (`valkey/valkey:8.1-alpine`, `999:1000`, `read_only: true`, `--aclfile /tmp/users.acl`) use `profiles: [isolated, test]` (no `-isolated`/`-test` suffix, no static `stratum.mode` label) and attach **ONLY** to `app_internal`.
   - `docker-compose.outbound.yml` attaches `stratum_outbound` **exclusively** to `sharelatex-isolated` (`profiles: ["isolated"]`) for optional SMTP relay — never to engines or `test`.
3. **Valkey 8.1 ACL Contract:**
   - Overleaf CE `5.5.0` natively authenticates via `OVERLEAF_REDIS_PASS` / `REDIS_PASSWORD` without an `OVERLEAF_REDIS_USER` env var. Inside private `app_internal`, `/tmp/users.acl` (`0600`) configures `user default on >$VALKEY_PASSWORD ~* &* +@all -@dangerous -acl -config -module -debug -shutdown -save -bgsave -bgrewriteaof -replicaof -slaveof -keys` and `user healthcheck on >$VALKEY_HEALTHCHECK_PASSWORD -@all +ping` (strict left-to-right rule order), checked via `REDISCLI_AUTH` (`--user healthcheck`).
4. **TeX & Secret Hardening (`CON-08`):**
   - Keep `ENABLE_SHELL_ESCAPE: "${ENABLE_SHELL_ESCAPE:-false}"`, `shell_escape = 0`, `openout_any = p`, no `gnuplot`/`inkscape` in `shell_escape_commands`, ImageMagick `PDF/EPS/PS/XPS` restrictions, safe Mongo URI encoding before `exec /sbin/my_init`, and 1:1 `.env.example` <-> `docker-compose*.yml` parity.
   - **Never read, print, modify, stage, or delete a local `.env` file** (`AUDIT*.md` and `AUDITORIA*.md` are excluded in `.gitignore` and `.dockerignore`). Validate always via `--env-file .env.example`.

## Validation Commands
```bash
for p in isolated test; do
  docker compose --env-file .env.example --profile "$p" config --quiet
done
docker compose --env-file .env.example -f docker-compose.yml -f docker-compose.outbound.yml --profile isolated config --quiet
docker run --rm -i ghcr.io/hadolint/hadolint:v2.12.0-alpine hadolint --ignore DL3002 - < Dockerfile
docker run --rm -v "$(pwd)/..:/work" -w /work python:3.12-alpine sh -c "pip install -q pyyaml && python -B stratum-core/tests/validate_specs.py"
```

## Metadata & Legal Notices
- **Revision:** `3.2.0` (`sharelatex/sharelatex:5.5.0`, `mongo:8.0`, `valkey/valkey:8.1-alpine`)
- **Architect, Designer & Project Owner:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group *(architect and designer; not the code creator)* — [https://stratum.isora.com.co](https://stratum.isora.com.co)
- **Code Generation & AI Engineering:** Google Antigravity AI · DeepSeek *(initial v1 code generation)*
- **License:** Apache-2.0 (`LICENSE`; see `THIRD-PARTY-NOTICES.md` for Overleaf CE **AGPL-3.0** and MongoDB **SSPL v1** notices).
