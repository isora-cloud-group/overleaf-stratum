# Manual de Operación y Despliegue Paso a Paso — Stratum-Overleaf
### Stratum Sovereign Multi-Tenant Architecture (`v3.0.0`) — Isolation-by-Design Tooling Suite

> **«Aislamiento por diseño, no por disciplina»**  
> *(“Isolation by design, not by discipline”)*  
>  
> *Stratum es una arquitectura de referencia y un conjunto de herramientas para operar aplicaciones aisladas mediante **namespaces de red del kernel Linux (`internal: true`) y reglas `DOCKER-USER`**, reduciendo la dependencia de la disciplina operativa. No constituye garantía de resultado.*

**Componente:** Estudio Colaborativo LaTeX (Overleaf CE `5.5.0` — TeX Live `scheme-full` — Tier 3)  
**Versión:** `3.2.0` *(Alineado con Stratum Core `v3.0.0`)*  
**Licencia:** Apache License, Version 2.0 (`Apache-2.0`)  
**Titularidad y Arquitectura:** Sandra Gabriela Puerto Torres (SGPT) / Isora Cloud Group  
**Ingeniería IA:** Google Antigravity AI · DeepSeek  
**Avisos de Terceros:** [THIRD-PARTY-NOTICES.md](../THIRD-PARTY-NOTICES.md) *(incluye avisos **AGPL-3.0** y **SSPL v1** para revisión legal)*  
**Contacto y Soporte:** `contact@isora.com.co` | [https://stratum.isora.com.co](https://stratum.isora.com.co) | [https://sandrapuerto.com](https://sandrapuerto.com)

---

## 📋 Tabla de Contenidos
1. [Matriz Honesta de 4 Escenarios y Arquitectura](#1-matriz-honesta-de-4-escenarios-y-arquitectura)
2. [Requisitos Previos y Aviso de Migración a Valkey 8.1](#2-requisitos-previos-y-aviso-de-migración-a-valkey-81)
3. [Paso 1: Aprovisionar Base de Datos y Secretos con Stratum-CLI](#3-paso-1-aprovisionar-base-de-datos-y-secretos-con-stratum-cli)
4. [Paso 2: Configuración del Archivo `.env`](#4-paso-2-configuración-del-archivo-env)
5. [Paso 3: Construcción de la Imagen Endurecida (TeX Live Scheme-Full)](#5-paso-3-construcción-de-la-imagen-endurecida-tex-live-scheme-full)
6. [Paso 4: Despliegue por Escenario (4 Perfiles + Outbound Opcional)](#6-paso-4-despliegue-por-escenario-4-perfiles--outbound-opcional)
7. [Paso 5: Creación del Primer Administrador (`/launchpad` / CLI)](#7-paso-5-creación-del-primer-administrador-launchpad--cli)
8. [Paso 6: Publicación de Ruta L7 (`multi-org*` vs `unique-org-dedicated`)](#8-paso-6-publicación-de-ruta-l7-multi-org-vs-unique-org-dedicated)
9. [Paso 7: Verificación del Compilador y Auditoría (`stratum doctor`)](#9-paso-7-verificación-del-compilador-y-auditoría-stratum-doctor)
10. [Respaldos, Responsabilidad Compartida y Troubleshooting](#10-respaldos-responsabilidad-compartida-y-troubleshooting)

---

## 1. Matriz Honesta de 4 Escenarios y Arquitectura

Todos los servicios en `docker-compose.yml` declaran `profiles:` explícitos (cero servicios sin perfil). Overleaf soporta **4 escenarios**:

| Perfil (`--profile`) | Topología de Red | MongoDB `8.0` (`rs0`) | Valkey `8.1` (`ACL`) | Puertos Host | Recomendación |
|---|---|---|---|---|---|
| **`multi-org`** | `sharelatex` en `stratum_<org>_internal` | Central `stratum-core` (`stratum-database-nginx:27017`) | Valkey soberano de `stratum-org` | Ninguno | Soportado |
| **`multi-org-dedicated`** | `sharelatex` dual (`stratum_<org>_internal` + `app_internal` `internal:true`) | Dedicado `mongo:27017` en `app_internal` | Dedicado `valkey:6379` en `app_internal` | Ninguno | **Recomendado en Multi-Org** |
| **`unique-org-dedicated`** | `sharelatex` dual (`stratum_applications` alias `app-overleaf` + `app_internal` `internal:true`) | Dedicado `mongo:27017` en `app_internal` | Dedicado `valkey:6379` en `app_internal` | Ninguno | **Requerido y Recomendado en Mono-Org** |
| **`standalone`** | Solo `app_internal` (`internal:true`), sin `stratum-core` ni `stratum-org` | Dedicado `mongo:27017` en `app_internal` | Dedicado `valkey:6379` en `app_internal` | `127.0.0.1:${APP_LOCAL_PORT:-8080}:80` | Solo Dev / Staging |

> **¿Por qué NO existe perfil `unique-org` sin `-dedicated` para Overleaf?**  
> Overleaf exige **MongoDB con Replica Set (`rs0`)** y **Valkey**. En modo mono-organización (`stratum-core/gateway --profile unique-org`) no existe una isla `stratum-org` con Valkey propio y, por la superficie de compilación LaTeX, Overleaf no debe compartir motores sin aislamiento en `app_internal`.

> **Salida SMTP Opcional (`docker-compose.outbound.yml`):**  
> Apagada por defecto. Si requiere enviar correos por SMTP externo en producción, combine `-f docker-compose.yml -f docker-compose.outbound.yml --profile <perfil-prod>` para adjuntar `stratum_outbound` **únicamente** al contenedor web `sharelatex-*` (nunca a `mongo`, `mongo-init` o `valkey`).

---

## 2. Requisitos Previos y Aviso de Migración a Valkey 8.1

### 2.1 Infraestructura Previa
1. **`multi-org` / `multi-org-dedicated`:** `stratum-core` (`init-core-networks.sh`, `stratum-firewall.sh`, `dmz/`, y `database/` para `multi-org`) y `stratum-org` (`--profile multi-org --profile cache --profile tunnel`).
2. **`unique-org-dedicated`:** `stratum-core` (`dmz/` + `gateway/ --profile unique-org` que crea `stratum_applications`).
3. **`standalone`:** Únicamente Docker Engine `24.0+` y Docker Compose `v2.20+`.

### 2.2 Aviso Obligatorio de Drenaje de Colas (Migración Redis -> Valkey 8.1)
> [!WARNING]
> **Drene las Colas y Sesiones Activas Antes de Migrar desde Redis Legado hacia Valkey 8.1:**  
> Stratum configura el bus en memoria de forma volátil (`--save "" --appendonly no`, ADR-0005). Antes de reemplazar un contenedor `redis` legado por `valkey` (`valkey/valkey:8.1-alpine`), detenga los editores/trabajos en curso y drene las colas pendientes antes de reiniciar con el nuevo perfil.  
> *(Uso nominativo: `OVERLEAF_REDIS_*`, `REDISCLI_AUTH` y el alias `redis` se mantienen estrictamente de forma nominativa para compatibilidad de protocolo RESP2/RESP3 frente a la marca Redis®.)*

---

## 3. Paso 1: Aprovisionar Base de Datos y Secretos con Stratum-CLI

En perfil **`multi-org`** (MongoDB central en `stratum-core`), cree la base y usuario con privilegio mínimo `<org>_overleaf`:
```bash
stratum db create <org> overleaf -e mongo
```
*(En `multi-org-dedicated`, `unique-org-dedicated` y `standalone`, el contenedor `mongo-init` inicializa `rs0` y crea automáticamente el usuario `DB_USER` en `DB_NAME` dentro de `app_internal`.)*

Genere secretos criptográficos de al menos 32 bytes con `stratum-cli`:
```bash
stratum secret -l 32 -n 4 -q
```

---

## 4. Paso 2: Configuración del Archivo `.env`

```bash
cp .env.example .env && chmod 600 .env
```

### Variables Clave del Contrato Uniforme

| Variable | Uso | Ejemplo |
| :--- | :--- | :--- |
| `APP_PROJECT` | Alias `app-${APP_PROJECT}` en `stratum_applications` | `overleaf` |
| `TENANT_ORG` | Identificador de organización (sin espacios) | `acme` |
| `APP_LOCAL_PORT` | Puerto local **solo** para `--profile standalone` (`127.0.0.1`) | `8080` |
| `DB_HOST` / `MONGO_HOST` | Host MongoDB en `multi-org` (`*-dedicated`/`standalone` usan `mongo`) | `stratum-database-nginx` |
| `DB_NAME` / `MONGO_DB_NAME` | Nombre de base de datos aislada | `acme_overleaf` |
| `DB_USER` / `MONGO_APP_USER` | Usuario `readWrite` en MongoDB | `acme_overleaf` |
| `DB_PASSWORD` / `MONGO_APP_PASSWORD` | Contraseña del usuario de aplicación | *(Secreto >= 24 chars)* |
| `MONGO_ROOT_PASSWORD` | Contraseña root de `mongo:8.0` en `*-dedicated` y `standalone` | *(Secreto >= 24 chars)* |
| `CACHE_HOST` / `CACHE_PASSWORD` | Host (`valkey`) y contraseña ACL de Valkey 8.1 | `valkey` / *(Secreto)* |
| `OVERLEAF_SITE_URL` | URL externa HTTPS (o `http://127.0.0.1:8080` en `standalone`) | `https://latex.example.com` |
| `OVERLEAF_SESSION_SECRET` | Secreto de firma de cookies de sesión (32+ bytes) | *(Secreto de `stratum secret`)* |
| `OVERLEAF_INVITE_TOKEN_SECRET` | Secreto de tokens de invitación (32+ bytes) | *(Secreto de `stratum secret`)* |
| `ENABLE_SHELL_ESCAPE` | Hardening `CON-08`: **mantener en `false` por defecto** | `false` |
| `COMPILE_TIMEOUT` | Límite de tiempo de compilación LaTeX (segundos) | `240` |
| `OVERLEAF_DATA_DIR` | Almacenamiento persistente en host fuera del repo Git | `../containered/overleaf` |

---

## 5. Paso 3: Construcción de la Imagen Endurecida (TeX Live Scheme-Full)

```bash
# Validar sin cargar .env real (o usando .env ya configurado):
docker compose --env-file .env.example --profile unique-org-dedicated config --quiet

# Construir imagen fijada sobre sharelatex/sharelatex:5.5.0:
docker compose --profile unique-org-dedicated build
```
*(La imagen resultante queda etiquetada como `stratum-overleaf:3.2.0`. Incluye `.dockerignore` estricto que bloquea `.env`, `.env.*`, `.git`, `data/`, `AUDITORIA.md` y `*.log` del contexto Docker. `Dockerfile` mantiene `shell_escape = 0`, sin `gnuplot`, sin `inkscape` en `shell_escape_commands` y sin relajar ImageMagick `PS/EPS/XPS`.)*

---

## 6. Paso 4: Despliegue por Escenario (4 Perfiles + Outbound Opcional)

Seleccione **exactamente un** perfil según su arquitectura:

```bash
# Opción 1 (Recomendada en Mono-Org): unique-org-dedicated
docker compose --profile unique-org-dedicated up -d

# Opción 2 (Recomendada en Multi-Org): multi-org-dedicated
docker compose --profile multi-org-dedicated up -d

# Opción 3 (Multi-Org estándar con Mongo central + Valkey de stratum-org):
docker compose --profile multi-org up -d

# Opción 4 (Solo desarrollo local, enlazado estrictamente a 127.0.0.1):
docker compose --profile standalone up -d

# Opcional: habilitar salida SMTP externa en producción (requiere init-core-networks.sh --with-outbound):
docker compose -f docker-compose.yml -f docker-compose.outbound.yml --profile unique-org-dedicated up -d
```

Verifique el estado de los contenedores:
```bash
docker compose --profile unique-org-dedicated ps
```
En perfiles `*-dedicated` y `standalone`, observará `sharelatex-*`, `...-mongo` (`healthy`), `...-mongo-init` (`Exited (0)`) y `...-valkey` (`healthy`).

---

## 7. Paso 5: Creación del Primer Administrador (`/launchpad` / CLI)

1. Vía web en primera inicialización: visite `https://latex.example.com/launchpad` (o `http://127.0.0.1:8080/launchpad` en `standalone`).
2. O vía CLI dentro del contenedor (ajuste el nombre según su perfil):
   ```bash
   # unique-org-dedicated:
   docker exec -it stratum-app-overleaf /bin/bash -c \
     "cd /overleaf/services/web && bin/grunt user:create-admin --email=admin@example.com"

   # multi-org-dedicated:
   docker exec -it stratum-app-${TENANT_ORG}-overleaf-dedicated /bin/bash -c \
     "cd /overleaf/services/web && bin/grunt user:create-admin --email=admin@example.com"
   ```

---

## 8. Paso 6: Publicación de Ruta L7 (`multi-org*` vs `unique-org-dedicated`)

### En `multi-org` / `multi-org-dedicated` (`stratum-org`)
Registre la ruta en el enrutador de la organización con `stratum-cli` (WebSockets está habilitado por defecto en `stratum route add`):
```bash
stratum route add <org> overleaf --domain latex.example.com --target overleaf:80 --max-body 250M
```

### En `unique-org-dedicated` (`stratum-core/gateway` NPM + `stratum-apps-gatekeeper`)
Verifique el alias `app-overleaf` en `stratum_applications` y genere el bloque exacto para *NPM -> Custom Nginx Configuration*:
```bash
stratum route unique-org overleaf --port 80 --domain latex.example.com --check
```
Pegue en NPM (Proxy Host hacia `stratum-apps-gatekeeper:8080`, WebSockets activado):
```nginx
proxy_set_header X-Stratum-Upstream "app-overleaf";
proxy_set_header X-Stratum-Port "80";
```

---

## 9. Paso 7: Verificación del Compilador y Auditoría (`stratum doctor`)

1. Cree un proyecto de prueba en Overleaf con `amsmath` y `tikz` y haga clic en **Recompile**.
2. Verifique aislamiento, redes `internal: true`, ausencia de puertos en `0.0.0.0` y ACLs de Valkey:
   ```bash
   stratum doctor --live-probes

   # Validar que Valkey bloquea CONFIG GET por ACL:
   docker exec stratum-app-tenant-overleaf-valkey sh -c 'REDISCLI_AUTH="$VALKEY_PASSWORD" valkey-cli CONFIG GET maxmemory'
   ```

---

## 10. Respaldos, Responsabilidad Compartida y Troubleshooting

### Respaldos
- **Documentos y repositorios Git del inquilino (`OVERLEAF_DATA_DIR`):**
  ```bash
  tar -czf /opt/${TENANT_ORG}/backups/overleaf_data_$(date +%Y%m%d_%H%M%S).tar.gz -C /opt/${TENANT_ORG}/containered/overleaf .
  ```
- **Base de datos MongoDB en `multi-org`:**
  ```bash
  stratum backup <org> overleaf -e mongo
  ```
- **Base de datos MongoDB en `*-dedicated`:**
  ```bash
  docker exec -e HOME=/tmp -e MONGO_ROOT_USERNAME -e MONGO_ROOT_PASSWORD -e DB_NAME \
    stratum-app-${TENANT_ORG}-overleaf-mongo bash -c \
    'mongodump -u "$MONGO_ROOT_USERNAME" --authenticationDatabase admin --config <(printf "password: %s\n" "$MONGO_ROOT_PASSWORD") --db "$DB_NAME" --gzip --archive' \
    > overleaf_mongo_$(date +%Y%m%d_%H%M%S).archive.gz
  ```

### Modelo de Responsabilidad Compartida
- **Stratum garantiza:** aislamiento entre organizaciones, barreras `internal: true`, firewall `DOCKER-USER` en núcleo, confinamiento de `mongo`/`valkey` en `app_internal`, y `ENABLE_SHELL_ESCAPE=false` por defecto.
- **El operador asume:** el riesgo residual intra-organización si usa `multi-org` estándar en lugar de `multi-org-dedicated`, el riesgo de RCE si habilita `ENABLE_SHELL_ESCAPE=true`, la gestión de acceso de usuarios, y la revisión legal de **AGPL-3.0** / **SSPL v1** en [THIRD-PARTY-NOTICES.md](../THIRD-PARTY-NOTICES.md).

### Troubleshooting
- **Error `MongoServerError: Authentication failed`:** verifique que `DB_PASSWORD` / `MONGO_APP_PASSWORD` coincida con `mongo-init` o ejecute `stratum db rotate-password <org> overleaf -e mongo` en `multi-org`.
- **Error `Connection Lost` en editor:** confirme que WebSockets (`Upgrade` / `Connection`) estén activos en `stratum-org` o NPM.
- **Compilación lenta o timeout:** aumente `COMPILE_TIMEOUT` en `docker-compose.yml` o `.env` y ajuste `OVERLEAF_TMPFS_SIZE=2048m`.
