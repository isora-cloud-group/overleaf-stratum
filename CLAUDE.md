# CLAUDE.md — Stratum-Overleaf Guidelines & Architecture Directives

> **«Aislamiento por diseño, no por disciplina»** — *(“Isolation by design, not by discipline”)*

## Repository Overview
`stratum-overleaf` packages a customized **Overleaf Community Edition** deployment equipped with **TeX Live 2026 Scheme-Full** for the **Stratum Sovereign Multi-Tenant Architecture**. It operates as an isolated **Consumer Workload (Tier 3)**.

## Architectural Constraints
1. **Network Boundary:**
   - Attached strictly to `stratum_${TENANT_ORG}_internal`.
   - Never exposes host ports; ingress is terminated at the organization Nginx router.
2. **Persistence & In-Memory Layer:**
   - MongoDB: Document store consumed via split-horizon at `stratum-database-nginx:27017`.
   - Redis: Dedicated sovereign local container for real-time operational transforms and WebSockets.
3. **Hardening & Performance:**
   - Tini init (`init: true`) to reap orphaned LaTeX compilation processes.
   - `tmpfs` on `/tmp` for volatile in-memory compilation RAM (reduces SSD wear and boosts build speed).
   - `ALLOW_MONGO_ADMIN_CHECK_FAILURES="true"` to prevent cold-start crashes in unprivileged tenant DB accounts.
   - Fixed `OVERLEAF_SESSION_SECRET` to prevent mass logout on container redeploys.

## Validation Commands
```bash
# Validate Docker Compose configuration:
docker compose config

# Build TeX Live Scheme-Full image:
docker compose build sharelatex

# Check container health and logs:
docker compose ps
docker compose logs sharelatex --tail 50
```

## Attribution & Legal
- **Author & Platform Architecture:** Sandra Gabriela Puerto Torres / Isora Cloud Group
- **License:** Apache License, Version 2.0 (Apache-2.0)
- **Safe Harbor Notice:** Overleaf Community Edition is open-source software licensed under AGPL-3.0 by Digital Science / Overleaf. Packaging, orchestration, and configuration are licensed under Apache-2.0.
- **Version:** 3.1.0
