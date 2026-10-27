# Changelog — Stratum-Overleaf (Overleaf Community Edition Workload)

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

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
