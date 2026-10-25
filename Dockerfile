# ============================================================================
# STRATUM-CORE - Overleaf Community Edition Ultra-Full Image
# Repository: stratum-apps / overleaf
# Isolation by design, not by discipline.
# ============================================================================
#
# Component ......... overleaf
# Function .......... Hardened Dockerfile installing full TeX Live (scheme-full),
#                     universal typography, document converters (Inkscape, ImageMagick,
#                     Ghostscript), Python Pygments (minted), TeX memory expansion,
#                     and pre-cached font maps for 6+ months unattended production.
# Artifact .......... Dockerfile
# Revision .......... 3.1.0
# Status ............ Production
# ============================================================================

ARG SHARELATEX_VERSION=latest
FROM sharelatex/sharelatex:${SHARELATEX_VERSION}

USER root

# Inhibit interactive prompts during Debian package installations
ENV DEBIAN_FRONTEND=noninteractive

# ----------------------------------------------------------------------------
# 1. System Utilities, Python Syntax Engine, and Universal Typography
# ----------------------------------------------------------------------------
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
# 2. Relax ImageMagick Security Policy & Resource Caps for High-Res Graphics
# ----------------------------------------------------------------------------
RUN for policy in /etc/ImageMagick-*/policy.xml; do \
        if [ -f "$policy" ]; then \
            sed -i -E 's/rights="none"\s*pattern="(PDF|EPS|PS|XPS)"/rights="read|write" pattern="\1"/gi' "$policy"; \
            sed -i -E 's/pattern="(PDF|EPS|PS|XPS)"\s*rights="none"/pattern="\1" rights="read|write"/gi' "$policy"; \
            sed -i -E 's/name="memory" value="[0-9]+[A-Za-z]+"/name="memory" value="2GiB"/gi' "$policy"; \
            sed -i -E 's/name="disk" value="[0-9]+[A-Za-z]+"/name="disk" value="8GiB"/gi' "$policy"; \
            sed -i -E 's/name="area" value="[0-9]+[A-Za-z]+"/name="area" value="1GiB"/gi' "$policy"; \
            sed -i -E 's/name="width" value="[0-9]+[A-Za-z]+"/name="width" value="64KP"/gi' "$policy"; \
            sed -i -E 's/name="height" value="[0-9]+[A-Za-z]+"/name="height" value="64KP"/gi' "$policy"; \
        fi; \
    done

# ----------------------------------------------------------------------------
# 3. Native TeX Live Full Scheme (All 4,500+ CTAN Packages via tlmgr)
# ----------------------------------------------------------------------------
RUN tlmgr option repository https://mirror.ctan.org/systems/texlive/tlnet \
    && (tlmgr update --self --all || true) \
    && (tlmgr install --verify-repo=none scheme-full || tlmgr install scheme-full) \
    && (tlmgr path add || true)

# ----------------------------------------------------------------------------
# 4. TeX Memory Capacity Expansion & Shell-Escape Configuration
# ----------------------------------------------------------------------------
RUN mkdir -p /usr/local/texlive/texmf-local/web2c \
    && echo "% Tuned TeX Live memory and runtime configuration for enterprise workloads" > /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "main_memory = 12000000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "extra_mem_bot = 12000000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "font_mem_size = 12000000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "pool_size = 12000000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "string_vacancies = 1500000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "buf_size = 6000000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "save_size = 1000000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "stack_size = 1000000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "max_print_line = 1000" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "openout_any = p" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "shell_escape = p" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf \
    && echo "shell_escape_commands = bibtex,bibtex8,kpsewhich,makeindex,mpost,repstopdf,pygmentize,inkscape,gnuplot,epstopdf" >> /usr/local/texlive/texmf-local/web2c/texmf.cnf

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

LABEL org.opencontainers.image.authors="Sandra Gabriela Puerto Torres / Isora Cloud Group <contact@isora.com.co>" \
      org.opencontainers.image.vendor="Isora Cloud Group" \
      com.isora.website="https://stratum.isora.com.co" \
      com.isora.security="security@isora.com.co" \
      com.stratum-core.component="consumer-workload" \
      com.stratum-core.workload="overleaf-full-unattended" \
      com.stratum-core.revision="3.1.0" \
      com.stratum-core.slogan="Isolation by design, not by discipline."
