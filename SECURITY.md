# Security Policy

**Repository:** `stratum-overleaf` *(overleaf-stratum)*  
**Security Operations:** security@isora.com.co  
**General Contact:** contact@isora.com.co  
**Revision:** 3.1.0  
**Status:** Production  

---

## 1. Supported Versions

Security updates are provided for the following active revisions:

| Component | Supported Revision | Status |
|---|---|---|
| `sharelatex` | 3.1.x | :white_check_mark: Active / Supported |
| Platform Baseline | 2.x / 3.x | :white_check_mark: Supported |
| Older releases (Legacy Core Islands) | < 2.0 | :x: Unsupported |

The current revision of each component is declared in the header and Document Control table of its respective `docker-compose.yml` and `README.md`. Consumers are expected to track the current revisions of the repository.

---

## 2. Reporting a Vulnerability

**Do not report security vulnerabilities through public GitHub issues, discussions, or any other public channel.**

To report a vulnerability, send an email to:

> **security@isora.com.co**

Include the following information in the report:

1. **Type of vulnerability:** A short classification (e.g., privilege escalation, lateral movement, compiler breakout, container escape, misconfiguration).
2. **Affected component:** Specify `sharelatex`, `docker-compose.yml`, or the workload as a whole.
3. **Affected revision:** The revision number declared in the component's header (e.g., 2.0.0).
4. **Description:** A precise description of the issue and the conditions under which it manifests.
5. **Reproduction steps:** A minimal, reproducible sequence of actions demonstrating the vulnerability.
6. **Impact assessment:** An evaluation of the potential consequences if left unaddressed.
7. **Suggested remediation:** Optional. Any proposed patch or mitigation.

If the report contains sensitive information, encrypt the communication or arrange a secure channel via an initial unencrypted email containing no sensitive details.

---

## 3. Response Timeline

The following timeline is committed on a best-effort basis:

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

1. **Report received:** The reporter receives acknowledgment.
2. **Triage:** The issue is reproduced and classified.
3. **Remediation:** A fix is developed and validated in a staging environment.
4. **Release:** The fix is published as a new revision of the affected component.
5. **Advisory:** A public disclosure advisory is issued with credit to the reporter unless anonymity is requested.

---

## 5. Scope

### 5.1 In scope

- Configuration errors in `docker-compose.yml` or container capability grants.
- LaTeX compiler sandboxing bypasses or escape mechanisms leading to container compromise.
- Lateral movement vectors out of the declared tenant internal network (`stratum_${TENANT_ORG}_internal`).
- Hardcoded secrets, keys, or credentials in version-controlled manifests.
- Privilege escalation via mounted host storage (`/var/lib/overleaf`).

### 5.2 Out of scope

- Vulnerabilities in upstream TeX Live binaries or CTAN packages.
- Vulnerabilities in upstream Overleaf Community Edition source code.
- Denial-of-service attacks requiring physical or root access to the host.
- Social engineering against infrastructure operators.
- Vulnerabilities in host-level OS configuration (firewall, SSH, kernel).

---

## 6. Safe Harbor

Security research conducted in good faith against deployments of `stratum-apps/overleaf` is considered authorized. The maintainer will not pursue legal action against researchers adhering to standard responsible disclosure guidelines.

---

## 7. Security Hardening Controls for Operators

1. **No Host Published Ports:** This service publishes zero ports to the physical host interface. All web ingress must route exclusively through the organization's boundary client or reverse proxy.
2. **`OVERLEAF_ALLOW_PUBLIC_ACCESS=false`:** Disables open registration, ensuring access control is enforced at the organization's edge boundary (e.g., Cloudflare Access, SAML/IdP).
3. **Resource Bounding:** Enforces `mem_limit: 4G` and `pids_limit: 500` to prevent compiler fork bombs and memory exhaustion attacks.
4. **Privilege Confinement:** Applies `security_opt: [no-new-privileges:true]` across runtime containers.
5. **Least Privilege Capabilities:** Retains only required capabilities (`CHOWN`, `DAC_OVERRIDE`, `FOWNER`, `SETGID`, `SETUID`, `NET_BIND_SERVICE`).

---

## 8. Document Control

| Field | Value |
|---|---|
| Repository | `stratum-overleaf` *(overleaf-stratum)* |
| Maintainer | Sandra Gabriela Puerto Torres / Isora Cloud Group (security@isora.com.co) |
| Revision | 2.1.0 |
| Status | Production |
| Classification | Public Security Policy |