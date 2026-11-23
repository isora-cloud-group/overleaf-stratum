# Manual de Operación y Despliegue — Stratum-Overleaf
### Arquitectura Stratum Core `v3.0.0` · Revisión `3.2.0`

> **«Aislamiento por diseño, no por disciplina»**  
> *Stratum es una arquitectura de referencia y conjunto de herramientas para aislar cargas mediante **namespaces de red del kernel Linux (`internal: true`) y reglas `DOCKER-USER`**. No constituye garantía de resultado (obligación de medio, no de resultado).*

**Componente:** Estudio Colaborativo LaTeX (Overleaf CE `5.5.0` — TeX Live `scheme-full`)  
**Versión:** `3.2.0` (`sharelatex/sharelatex:5.5.0`, `mongo:8.0`, `valkey/valkey:8.1-alpine`)  
**Licencia:** Apache-2.0 ([THIRD-PARTY-NOTICES.md](../THIRD-PARTY-NOTICES.md) — **AGPL-3.0** / **SSPL v1**)  
**Titularidad y Arquitectura:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group  

---

## 1. Matriz de Modos Soportados (Solo `isolated` y `test`)

Overleaf requiere **MongoDB Replica Set (`rs0`)** y un bus en memoria **Valkey**, además de ejecutar compilación LaTeX. Por decisión arquitectónica (`stratum-core/tests/validate_specs.py`), **`stratum-overleaf` NO tiene modo `delegated`** y soporta únicamente:

| Perfil (`--profile`) | Topología de Red | MongoDB `8.0` (`rs0`) | Valkey `8.1` (`ACL`) | Puertos Host | Recomendación |
|---|---|---|---|---|---|
| **`isolated`** | `sharelatex-isolated` dual (`stratum_${TENANT_ORG}_internal` + `app_internal` `internal:true`) | Privado `mongo:27017` en `app_internal` | Privado `valkey:6379` en `app_internal` | Ninguno | **Producción (mono-org y multi-org)** |
| **`test`** | Solo `app_internal` (`internal:true`) + `test_local` (`enable_icc=false`) | Privado `mongo:27017` en `app_internal` | Privado `valkey:6379` en `app_internal` | `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` | Solo Dev / CI |
| `docker-compose.outbound.yml` | Adjunta `stratum_outbound` **únicamente** a `sharelatex-isolated` | N/A | N/A | Ninguno | Relay SMTP externo opcional |

*(En despliegues de una sola organización, cree una única isla en `stratum-org` + `tunnel/` y despliegue Overleaf con `--profile isolated`.)*

---

## 2. Aviso de Migración Redis -> Valkey 8.1

> [!WARNING]
> **Drene sesiones activas antes de migrar desde Redis legado a Valkey 8.1:**  
> Stratum opera Valkey en modo volátil (`--save "" --appendonly no`) con usuario dedicado `healthcheck` (`-@all +ping`), autenticación obligatoria en `default` y deshabilitación de comandos administrativos y `KEYS`. Identificadores como `OVERLEAF_REDIS_PASS` o alias `redis` se conservan únicamente de forma nominativa para compatibilidad de protocolo RESP2/RESP3.

---

## 3. Paso 1: Configuración de `.env` y Secretos

```bash
cp .env.example .env && chmod 600 .env
# Genere 6 secretos criptográficos (DB_PASSWORD, MONGO_ROOT_PASSWORD, CACHE_PASSWORD,
# VALKEY_HEALTHCHECK_PASSWORD, OVERLEAF_SESSION_SECRET, OVERLEAF_INVITE_TOKEN_SECRET):
stratum secret -l 32 -n 6 -q
```

Variables esenciales:
- `TENANT_ORG`: identificador de organización (obligatorio en `--profile isolated`; genera `stratum_${TENANT_ORG}_internal`).
- `DB_NAME` / `DB_USER` / `DB_PASSWORD`: base y usuario `readWrite` aprovisionados automáticamente por `mongo-init` sobre `rs0` (contraseña codificada por URI en arranque).
- `MONGO_ROOT_USERNAME` / `MONGO_ROOT_PASSWORD`: credenciales root internas de `mongo:8.0`.
- `CACHE_PASSWORD` / `VALKEY_HEALTHCHECK_PASSWORD`: secretos de `--aclfile /tmp/users.acl` (`0600`) en Valkey 8.1.
- `OVERLEAF_SITE_URL`: URL HTTPS en producción (o `http://127.0.0.1:8080` en `--profile test`).
- `ENABLE_SHELL_ESCAPE=false`: control `CON-08` (**mantener en `false`** salvo usuarios de plena confianza).

---

## 4. Paso 2: Validar, Construir y Desplegar

```bash
# Validar sintaxis y variables requeridas usando .env.example:
docker compose --env-file .env.example --profile isolated config --quiet

# Construir imagen endurecida (TeX Live scheme-full, ~25-45 min la primera vez):
docker compose --env-file .env --profile isolated build

# Iniciar en producción (--profile isolated):
docker compose --profile isolated up -d

# Opcional: habilitar salida SMTP externa solo en `sharelatex-isolated`:
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --profile isolated up -d

# Alternativa solo desarrollo/CI (127.0.0.1:8080):
docker compose --profile test up -d
```

---

## 5. Paso 3: Publicación de Ruta, Administrador y Auditoría

```bash
# Registrar ruta L7 + WebSockets en el router de la organización:
stratum route add <org> overleaf --domain latex.example.com --target overleaf:80 --max-body 250M

# Crear administrador inicial:
docker exec -it stratum-app-${TENANT_ORG}-overleaf-isolated /bin/bash -c \
  "cd /overleaf/services/web && bin/grunt user:create-admin --email=admin@example.com"

# Auditoría integral Stratum:
stratum doctor --live-probes
```

### Troubleshooting Rápido
- **`AUTH failed` / `NOPERM` en Valkey:** verifique `CACHE_PASSWORD` y `VALKEY_HEALTHCHECK_PASSWORD` en `.env` y reinicie `valkey` + `sharelatex-*`.
- **Compilación lenta / timeout:** ajuste `COMPILE_TIMEOUT` y `OVERLEAF_TMPFS_SIZE=2048m` en `.env`.
- **Respaldo de MongoDB (`rs0`) en `app_internal`:** use `mongodump` dentro de `stratum-app-${TENANT_ORG}-overleaf-mongo` con `HOME=/tmp` leyendo credenciales desde `stdin`.
