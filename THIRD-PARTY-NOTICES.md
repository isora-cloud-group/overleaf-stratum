# Third-Party Notices & Upstream Container Licenses — Stratum-Overleaf

> **Informational Notice — Not Legal Advice:**  
> Stratum-Overleaf (`stratum-overleaf` / `overleaf-stratum` — the infrastructure orchestration, Compose specifications, hardening baselines, and documentation created by **Sandra Gabriela Puerto Torres (SGPT)** / **Isora Cloud Group**) is licensed under the **Apache License, Version 2.0 (Apache-2.0)**. See [LICENSE](LICENSE) for the full text.  
>  
> When building and deploying this workload, operators pull, build upon, and execute upstream third-party container images and distribution packages governed by each upstream project's own license terms. This inventory summarizes declared upstream licenses for architectural transparency and compliance planning **without providing legal opinions or legal advice**. Before offering any deployment as a hosted or commercial managed service to external third parties, review all items marked **`[LEGAL-REVIEW-REQUIRED]`** with qualified intellectual property counsel.

---

## 1. Upstream Container Images & Packages Orchestrated by `stratum-overleaf`

| Image / Upstream Project | Role in `stratum-overleaf` | Declared Upstream License | Commercial / Managed Deployment Flag |
| :--- | :--- | :--- | :--- |
| **`sharelatex/sharelatex:5.5.0`** *(Overleaf Community Edition)* | Collaborative LaTeX web studio, editor, and CLSI compilation runtime | **AGPL-3.0** *(GNU Affero General Public License v3.0)* | **`[LEGAL-REVIEW-REQUIRED — MEDIUM/HIGH]`:** Network-interacting users of modified or hosted Overleaf CE deployments receive source-code availability rights under AGPL-3.0 (Section 13). Commercial branding and references are additionally subject to Overleaf's upstream Trademark Policy. |
| **TeX Live `scheme-full` & Debian Runtime Packages** | CTAN LaTeX packages (`4,500+`), fonts, Python Pygments, Ghostscript, ImageMagick, Poppler, Inkscape, Pandoc | **Mixed OSI / Free Licenses** *(LPPL, GPL-2.0/3.0, LGPL, MIT, BSD, Public Domain)* | Review image redistribution terms (especially GPL/AGPL components) if distributing pre-built container images rather than building locally from `Dockerfile`. |
| **`mongo:8.0`** *(MongoDB Community Server)* | Dedicated document store (`rs0` Replica Set) in `multi-org-dedicated`, `unique-org-dedicated`, and `standalone` (or centralized via `stratum-core`) | **SSPL v1** *(Server Side Public License v1)* | **`[LEGAL-REVIEW-REQUIRED — HIGH]`:** SSPL v1 Section 13 imposes broad copyleft obligations requiring release of management/orchestration service source code when offering the program's functionality as a third-party hosted or managed service ("offering the functionality of the Program as a service"). Validate with legal counsel prior to commercial SaaS or managed DBaaS offerings. |
| **`valkey/valkey:8.1-alpine`** | Sovereign in-memory Pub/Sub, mutex, and workspace cache broker (`app_internal` or `stratum-org`) | **BSD-3-Clause** *(Linux Foundation)* | **Permissive OSI License.** Replaces upstream Redis >= 7.4 (RSALv2 / SSPLv1 / AGPLv3). Retain upstream copyright and BSD-3-Clause license notices. |

---

## 2. Related Stratum Platform Context

When deploying `stratum-overleaf` integrated with Tier 1 (`stratum-core`) and Tier 2 (`stratum-org`), operators also orchestrate **`nginx:1.28-alpine`** (BSD-2-Clause), **`cloudflare/cloudflared:2026.2.0`** (Apache-2.0, subject to Cloudflare Zero Trust Service Terms), and in `unique-org-dedicated`, **`jc21/nginx-proxy-manager:2.12.3`** (MIT, bundling OpenResty/Certbot). Refer to the central `stratum-core` `THIRD-PARTY-NOTICES.md` for the full suite inventory.

---

## 3. Nominative Trademark Fair Use Notice

All product names and trademarks referenced in this repository — including **Overleaf®** (Digital Science / Overleaf), **MongoDB®** (MongoDB, Inc.), **Valkey™** (Linux Foundation), **Docker®**, **Nginx®**, **Cloudflare®**, and **Redis®** — remain the exclusive property of their respective trademark holders.  

Specifically, residual environment variables and network aliases such as `OVERLEAF_REDIS_HOST`, `OVERLEAF_REDIS_PORT`, `OVERLEAF_REDIS_PASS`, `REDIS_HOST`, `REDISCLI_AUTH`, and `redis` are preserved **strictly in a nominative, descriptive sense** to indicate **RESP2/RESP3 wire-protocol compatibility** for upstream Overleaf / `ioredis` clients connecting to **Valkey 8.1**, and do not imply endorsement, sponsorship, or affiliation.
