# Contributing to Stratum Overleaf Consumer Workload

Contributions to **Stratum Overleaf** are welcomed. This repository implements the Overleaf Community Edition collaborative LaTeX studio tailored for the **Stratum-Core Organization Island Architecture**.

---

## 1. Architectural Invariants

Every contribution must maintain the following architectural principles established by **Sandra Gabriela Puerto Torres**:

1. **Pure Consumer Workload:** This repository must NOT introduce reverse proxies (Nginx), central database clusters (MongoDB), or ingress tunnels. Persistent databases are consumed externally through the platform boundary; dedicated sovereign Redis is hosted locally for workload-scoped pub/sub. Ingress and persistence belong strictly to the Organization and Platform layers.
2. **Network Decoupling:** The workload must attach exclusively to the organization's internal network (`stratum_${TENANT_ORG}_internal`) via `external: true`.
3. **Tenant Agnosticism:** Never introduce organization-specific hardcoded names, paths, or credentials. All tenant properties must remain configurable through environment variables (`${TENANT_ORG}`).
4. **TeX Live Full Coverage:** Any image modification must retain full TeX Live coverage (`scheme-full`), essential fonts, and Pygments for syntax highlighting.
5. **Hardening Baseline:**
   * `no-new-privileges: true` on all services.
   * `pids_limit` and compute resource boundaries strictly preserved.
   * Zero host-published ports (`0.0.0.0` or `127.0.0.1`).

---

## 2. Contribution Workflow

1. **Fork the Repository:** Create a fork on GitHub.
2. **Create a Topic Branch:**
   ```bash
   git checkout -b feat/compiler-improvement
   ```
3. **Validate Compose Specifications:**
   Ensure your Compose files are valid and conform to Compose Specification v2:
   ```bash
   docker compose config
   ```
4. **Documentation Sync:**
   If a change impacts environment variables, container capabilities, or volume mounts, update `README.md` and the Document Control table.
5. **Commit Conventions:** Use concise, imperative commit messages:
   * `feat(dockerfile): add support for additional opentype fonts`
   * `fix(compose): update trusted proxy subnet declaration`
   * `docs(readme): clarify organization network contract`
6. **Submit a Pull Request:** Submit your PR against `main` with detailed justification and validation steps.

---

## 3. Security Considerations

Do not submit pull requests that relax hardening baselines (`pids_limit`, `mem_limit`, `no-new-privileges`, or network isolation) without explicit technical justification and CVE mitigation analysis.

For security vulnerability disclosures, refer to [SECURITY.md](SECURITY.md).