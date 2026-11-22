# ============================================================================
# STRATUM-OVERLEAF - Overleaf Community Edition Ultra-Full Image
# Repository: stratum-overleaf (overleaf-stratum)
# Isolation by design, not by discipline.
# ============================================================================
#
# Component ......... overleaf
# Function .......... Hardened Dockerfile installing full TeX Live (scheme-full),
#                     universal typography, document converters (Inkscape, ImageMagick,
#                     Ghostscript), Python Pygments (minted), TeX memory expansion,
#                     and pre-cached font maps for unattended production.
# Artifact .......... Dockerfile
# Revision .......... 3.2.0 (Stratum Architecture v3.0.0)
# Status ............ Production
# ============================================================================

ARG SHARELATEX_VERSION=5.5.0
FROM sharelatex/sharelatex:${SHARELATEX_VERSION}

USER root

SHELL ["/bin/bash", "-o", "pipefail", "-c"]

# Inhibit interactive prompts during Debian package installations
ENV DEBIAN_FRONTEND=noninteractive

# ----------------------------------------------------------------------------
# 1. System Utilities, Python Syntax Engine, and Universal Typography
# ----------------------------------------------------------------------------
# hadolint ignore=DL3008
RUN apt-get update && apt-get install -y --no-install-recommends \
    wget \
    curl \
    perl \
    ca-certificates \
    gnupg \
    xz-utils \
    python3 \
    python3-pygments \
    ghostscript \
    imagemagick \
    inkscape \
    librsvg2-bin \
    poppler-utils \
    graphviz \
    gnuplot-nox \
    pandoc \
    qpdf \
    chktex \
    lacheck \
    hunspell \
    hunspell-en-us \
    hunspell-es \
    fonts-noto \
    fonts-noto-cjk \
    fonts-noto-color-emoji \
    fonts-liberation \
    fonts-liberation2 \
    fonts-dejavu \
    fonts-dejavu-extra \
    fonts-lmodern \
    fonts-texgyre \
    fonts-roboto \
    fonts-roboto-slab \
    fonts-ebgaramond \
    fonts-ebgaramond-extra \
    fonts-firacode \
    fonts-inconsolata \
    fonts-font-awesome \
    && rm -rf /var/lib/apt/lists/*

# ----------------------------------------------------------------------------
# 2. Enforce ImageMagick Resource Caps (Keep PDF/PS/EPS/XPS Restricted — CON-08)
# ----------------------------------------------------------------------------
RUN for policy in /etc/ImageMagick-*/policy.xml; do \
        if [ -f "$policy" ]; then \
            sed -i -E 's/name="memory" value="[0-9]+[A-Za-z]+"/name="memory" value="2GiB"/gi' "$policy"; \
            sed -i -E 's/name="disk" value="[0-9]+[A-Za-z]+"/name="disk" value="8GiB"/gi' "$policy"; \
            sed -i -E 's/name="area" value="[0-9]+[A-Za-z]+"/name="area" value="1GiB"/gi' "$policy"; \
            sed -i -E 's/name="width" value="[0-9]+[A-Za-z]+"/name="width" value="64KP"/gi' "$policy"; \
            sed -i -E 's/name="height" value="[0-9]+[A-Za-z]+"/name="height" value="64KP"/gi' "$policy"; \
        fi; \
    done

# ----------------------------------------------------------------------------
# 3. Native TeX Live Full Scheme (Verified CTAN Repository via tlmgr + GPG)
# ----------------------------------------------------------------------------
RUN tlmgr option repository https://mirror.ctan.org/systems/texlive/tlnet \
    && (tlmgr update --self --all || true) \
    && tlmgr install scheme-full \
    && (tlmgr path add || true)

# ----------------------------------------------------------------------------
# 4. TeX Memory Capacity Expansion & Disabled Shell-Escape Baseline (CON-08)
# ----------------------------------------------------------------------------
RUN mkdir -p /usr/local/texlive/texmf-local/web2c \
    && { \
        echo "% Tuned TeX Live memory and hardened runtime configuration"; \
        echo "main_memory = 12000000"; \
        echo "extra_mem_bot = 12000000"; \
        echo "font_mem_size = 12000000"; \
        echo "pool_size = 12000000"; \
        echo "string_vacancies = 1500000"; \
        echo "buf_size = 6000000"; \
        echo "save_size = 1000000"; \
        echo "stack_size = 1000000"; \
        echo "max_print_line = 1000"; \
        echo "openout_any = p"; \
        echo "shell_escape = 0"; \
        echo "shell_escape_commands = bibtex,bibtex8,kpsewhich,makeindex,mpost,repstopdf,pygmentize,epstopdf"; \
    } > /usr/local/texlive/texmf-local/web2c/texmf.cnf

# ----------------------------------------------------------------------------
# 5. Pre-index Font Tables, LuaTeX Caches & TeX Hash Maps
# ----------------------------------------------------------------------------
RUN luaotfload-tool -fu || true \
    && fc-cache -f -v \
    && texhash \
    && (updmap-sys || true)

# ----------------------------------------------------------------------------
# 6. Security Baseline & Clean Runtime Environment
# ----------------------------------------------------------------------------
ENV OVERLEAF_ALLOW_PUBLIC_ACCESS=false
ENV TEXLIVE_PATH=/usr/local/texlive
# Ensure Yarn PnP loader hooks are permanently preserved for all Node.js processes
ENV NODE_OPTIONS="--require /overleaf/.pnp.cjs --import /overleaf/.pnp.register.mjs"
# Ensure migration runner binaries and Yarn caches are executable across all container users
RUN find /overleaf -type f -name "east" -exec chmod +x {} + 2>/dev/null || true \
    && (chmod -R a+rX /overleaf/.yarn 2>/dev/null || true)

HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD curl -fsS http://127.0.0.1:80/status || curl -fsS http://127.0.0.1:80/ || exit 1

LABEL org.opencontainers.image.authors="Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group <contact@isora.com.co>" \
      org.opencontainers.image.vendor="Isora Cloud Group" \
      com.isora.website="https://stratum.isora.com.co" \
      com.isora.security="security@isora.com.co" \
      com.stratum-core.component="consumer-workload" \
      com.stratum-core.workload="overleaf-full-unattended" \
      com.stratum-core.revision="3.2.0" \
      com.stratum-core.slogan="Isolation by design, not by discipline."
