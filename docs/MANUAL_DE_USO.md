# Manual de Operación y Despliegue Paso a Paso — Stratum-Overleaf
### Stratum Sovereign Multi-Tenant Architecture — Isolation-by-Design Tooling Suite

> **«Aislamiento por diseño, no por disciplina»**  
> *(“Isolation by design, not by discipline”)*
>
> *Stratum es una arquitectura de referencia y un conjunto de herramientas para operar múltiples organizaciones (inquilinos) sobre una misma infraestructura, con aislamiento de red por organización y un plano de control administrativo en línea de comandos. Está diseñada para reducir la dependencia de la disciplina operativa en el aislamiento entre inquilinos, y no constituye garantía de resultado.*

**Componente:** Estudio Colaborativo LaTeX (Overleaf Community Edition — TeX Live Scheme-Full — Tier 3)  
**Versión:** 3.1.0  
**Licencia:** Apache License, Version 2.0 (Apache-2.0)  
**Titularidad:** Sandra Gabriela Puerto Torres / Isora Cloud Group  
**Contacto y Soporte:** `contact@isora.com.co` | [https://sandrapuerto.com](https://sandrapuerto.com)

---

## 📋 Tabla de Contenidos
1. [Introducción y Arquitectura](#1-introducción-y-arquitectura)
2. [Requisitos Previos de Infraestructura](#2-requisitos-previos-de-infraestructura)
3. [Paso 1: Aprovisionar Base de Datos MongoDB con Stratum-CLI](#3-paso-1-aprovisionar-base-de-datos-mongodb-con-stratum-cli)
4. [Paso 2: Configuración del Archivo .env](#4-paso-2-configuración-del-archivo-env)
5. [Paso 3: Construcción de la Imagen con TeX Live Scheme-Full](#5-paso-3-construcción-de-la-imagen-con-tex-live-scheme-full)
6. [Paso 4: Despliegue y Puesta en Marcha](#6-paso-4-despliegue-y-puesta-en-marcha)
7. [Paso 5: Creación del Primer Usuario Administrador (/launchpad)](#7-paso-5-creación-del-primer-usuario-administrador-launchpad)
8. [Paso 6: Publicación de la Ruta L7 y Habilitación de WebSockets](#8-paso-6-publicación-de-la-ruta-l7-y-habilitación-de-websockets)
9. [Paso 7: Verificación del Compilador LaTeX](#9-paso-7-verificación-del-compilador-latex)
10. [Mantenimiento, Respaldos y Secretos](#10-mantenimiento-respaldos-y-secretos)
11. [Resolución de Problemas Frecuentes (Troubleshooting)](#11-resolución-de-problemas-frecuentes-troubleshooting)

---

## 1. Introducción y Arquitectura

`stratum-overleaf` despliega una instancia soberana y completamente aislada de **Overleaf Community Edition** equipada con **TeX Live 2026 Scheme-Full** (soporte total para compilar documentos científicos, libros, presentaciones Beamer y diagramas TikZ sin dependencias faltantes).

```
                  [stratum-org Router (Nginx L7 con WebSockets)]
                                         │
  ┌──────────────────────────────────────┴──────────────────────────────────────┐
  │ Red Interna Ciega: stratum_<org>_internal                                   │
  │                                                                             │
  │  ┌───────────────────────────────┐     ┌─────────────────────────────────┐  │
  │  │ stratum-app-<org>-overleaf    │     │ Redis Soberano                  │  │
  │  │ (ShareLaTeX + TeX Live Full)  │◄───►│ (Locks, WebSockets, Pub/Sub)    │  │
  │  └──────────────┬────────────────┘     └─────────────────────────────────┘  │
  │                 │                                                           │
  │                 ▼ Conecta a: stratum-database-nginx:27017                   │
  │  [Enrutado vía Split-Horizon hacia MongoDB rs0 en DMZ]                      │
  └─────────────────────────────────────────────────────────────────────────────┘
```

### Principios de Aislamiento
* **Cero Puertos en el Host:** Overleaf no publica puertos en `0.0.0.0` ni `127.0.0.1`.
* **Persistencia Documental Centralizada:** Los proyectos y documentos se almacenan en MongoDB a través del proxy L4 seguro de Stratum.
* **Bus en Memoria Dedicado:** El servidor Redis local maneja los cursores concurrentes y la edición en tiempo real de forma estrictamente privada para la organización.
* **Compilación Acelerada en Memoria (tmpfs):** El directorio de compilación intermedia `/tmp` reside en memoria RAM (tmpfs), lo que triplica la velocidad de compilación y evita el desgaste prematuro de unidades SSD.

---

## 2. Requisitos Previos de Infraestructura

Antes de desplegar Overleaf, verifique:

1. **Stratum-Core en Ejecución:** El clúster MongoDB (réplica `rs0`) debe estar en estado `healthy`:
   ```bash
   docker ps --filter "name=stratum-database-mongodb" --format "{{.Names}}: {{.Status}}"
   ```
2. **Isla Organizacional Activa:** La red `stratum_${TENANT_ORG}_internal` debe estar creada:
   ```bash
   docker network ls --filter "name=stratum_sgpt_internal"
   ```
3. **Recursos de Servidor Recomendados:**
   - Mínimo 4 GB de RAM (8 GB recomendados para compilaciones pesadas de TeX Live).
   - 20 GB de espacio libre en disco para la imagen completa de TeX Live.

---

## 3. Paso 1: Aprovisionar Base de Datos MongoDB con Stratum-CLI

Ejecute en la terminal del host el comando de aprovisionamiento de Stratum-CLI:

```bash
stratum db create <TENANT_ORG> overleaf --engine mongo
```

**Ejemplo para la organización `sgpt`:**
```bash
stratum db create sgpt overleaf --engine mongo
```

El CLI generará la base de datos `sgpt_overleaf`, el usuario `sgpt` con rol `readWrite` y emitirá la URI de conexión. **Copie esta URI para el siguiente paso.**

---

## 4. Paso 2: Configuración del Archivo .env

Cree el archivo `.env` a partir de la plantilla:

```bash
cp .env.example .env
nano .env
```

### Variables Críticas de Producción

| Variable | Descripción | Ejemplo |
| :--- | :--- | :--- |
| `TENANT_ORG` | Identificador único del inquilino | `sgpt` |
| `OVERLEAF_SITE_URL` | URL pública donde residirá Overleaf | `https://latex.acme.example.com` |
| `OVERLEAF_NAV_TITLE` | Título institucional en la barra de navegación | `Acme LaTeX Studio` |
| `OVERLEAF_SESSION_SECRET` | Secreto maestro de cookies de sesión | *(Generar cadena aleatoria de 48+ chars)* |
| `OVERLEAF_MONGO_URL` | Cadena de conexión hacia MongoDB | `mongodb://acme:<pass>@stratum-database-nginx:27017/acme_overleaf?authSource=acme_overleaf` |
| `REDIS_PASSWORD` | Contraseña del Redis soberano local | *(Generar contraseña segura)* |
| `OVERLEAF_ADMIN_EMAIL` | Correo del administrador inicial | `admin@acme.example.com` |

> [!IMPORTANT]
> Defina de forma fija `OVERLEAF_SESSION_SECRET` en su `.env`. Si no lo define, cada vez que reinicie o actualice el contenedor todos los usuarios conectados perderán su sesión y tendrán que volver a iniciarla.

---

## 5. Paso 3: Construcción de la Imagen con TeX Live Scheme-Full

La imagen personalizada incluye la colección completa de paquetes TeX Live 2026 instalada de forma desatendida. Para compilarla:

```bash
# Validar la sintaxis de docker compose
docker compose config

# Iniciar la construcción de la imagen (puede tomar 10-15 minutos según la velocidad de red)
docker compose build sharelatex
```

Una vez finalizada la compilación, la imagen quedará registrada localmente como `overleaf-full:latest`.

---

## 6. Paso 4: Despliegue y Puesta en Marcha

### Modo A: Producción Soberana en Stratum (Recomendado)
En producción, Overleaf se conecta automáticamente al Redis soberano de `stratum-org` y al MongoDB del Core mediante el proxy L4:

```bash
# Iniciar Overleaf conectado a la isla organizacional y al core
docker compose up -d
```

### Modo B: Staging / Pruebas Locales Autónomas (`--profile standalone`)
Si un desarrollador desea probar Overleaf en su máquina local sin tener levantado `stratum-core` ni `stratum-org`:
1. Descomente la sección `ports:` en `docker-compose.yml` (`- "8080:80"`).
2. Ejecute con el perfil `standalone` (este modo levanta automáticamente un MongoDB con Replica Set `rs0` y un Redis local dedicado):
```bash
docker compose --profile standalone up -d
```

### Verificación de Estado
```bash
docker compose ps
```

Debe confirmar que los contenedores se encuentran en ejecución:
* En Producción: `stratum-app-<org>-overleaf` (Estado `Up`)
* En Modo Standalone: `stratum-app-<org>-overleaf`, `...-redis`, `...-mongo-standalone`, `...-mongo-init`

Para monitorear el arranque inicial de Overleaf (toma ~30 segundos mientras sincroniza la base de datos):
```bash
docker compose logs -f sharelatex
```
Espere hasta observar el mensaje de inicialización completada (`Overleaf Community Edition started on port 80`).

---

## 7. Paso 5: Creación del Primer Usuario Administrador (/launchpad)

Overleaf CE cuenta con una ruta especial de inicialización única para crear la cuenta de superusuario:

1. Visite la URL de su instancia con la ruta `/launchpad`:
   ```
   https://latex.<org>.example.com/launchpad
   ```
2. Ingrese el correo electrónico del administrador (definido en `OVERLEAF_ADMIN_EMAIL`) y elija una contraseña segura.
3. Al completar el formulario, la ruta `/launchpad` se deshabilitará automáticamente para proteger la seguridad de la plataforma.

---

## 8. Paso 6: Publicación de la Ruta L7 y Habilitación de WebSockets

Para que los usuarios puedan colaborar en tiempo real sin desconexiones, el proxy inverso de Nginx en la isla `stratum-org` debe reenviar correctamente los encabezados HTTP `Upgrade` y `Connection`.

### Configuración Nginx en `stratum-org` (`nginx/conf.d/overleaf.conf`)

```nginx
server {
    listen 80;
    server_name latex.acme.example.com;

    client_max_body_size 128M;

    location / {
        proxy_pass http://stratum-app-acme-overleaf:80;
        proxy_set_header Host $host;
        proxy_set_header X-Real-IP $remote_addr;
        proxy_set_header X-Forwarded-For $proxy_add_x_forwarded_for;
        proxy_set_header X-Forwarded-Proto $scheme;

        # Configuración Indispensable para Colaboración en Tiempo Real (WebSockets)
        proxy_http_version 1.1;
        proxy_set_header Upgrade $http_upgrade;
        proxy_set_header Connection "upgrade";
        
        proxy_read_timeout 600s;
        proxy_send_timeout 600s;
    }
}
```

Recargue la configuración del enrutador de frontera:
```bash
docker exec stratum-org-sgpt-nginx nginx -s reload
```

---

## 9. Paso 7: Verificación del Compilador LaTeX

Cree un nuevo proyecto de prueba en la interfaz web de Overleaf y pegue el siguiente fragmento para validar la compilación de bibliografía, paquetes matemáticos y gráficos vectoriales TikZ:

```latex
\documentclass{article}
\usepackage[utf8]{inputenc}
\usepackage{amsmath, amssymb}
\usepackage{tikz}

\title{Prueba de Compilación Stratum Overleaf}
\author{Isora Cloud Group}
\date{\today}

\begin{document}
\maketitle

\section{Prueba de Motor Vectorial TikZ}
A continuación se renderiza un nodo vectorial:

\begin{center}
\begin{tikzpicture}
    \node[draw=blue!80, fill=blue!10, rounded corners, inner sep=8pt] {Aislamiento por diseño};
\end{tikzpicture}
\end{center}

\end{document}
```

Haga clic en **Recompile**. El PDF debe generarse instantáneamente y sin errores de paquetes no encontrados.

---

## 10. Mantenimiento, Respaldos y Secretos

### Respaldo de Proyectos y Documentos
Los proyectos residen en dos ubicaciones que deben respaldarse periódicamente:
1. **Base de Datos MongoDB:**
   ```bash
   stratum backup create <org> --engine mongo
   ```
2. **Archivos de Usuarios y Plantillas:**
   El volumen local `./data/overleaf_data` montado en el host contiene las imágenes y archivos subidos por los usuarios. Respalde este directorio con `tar` o rsync hacia su almacenamiento seguro.

---

## 11. Resolución de Problemas Frecuentes (Troubleshooting)

### Error: `Connection Lost / Reconnecting...` permanente en el editor
* **Causa:** El Gateway perimetral o el Nginx de la isla no tienen habilitado el soporte de WebSockets (`Upgrade` / `Connection`).
* **Solución:** Compruebe que la directiva `proxy_set_header Upgrade $http_upgrade;` esté presente en la configuración de Nginx y que en Nginx Proxy Manager (NPM) la casilla **"WebSockets Support"** esté activada.

### Error: `Cold-start failure / MongoServerError: Authentication failed`
* **Causa:** La base de datos o el usuario no existen en MongoDB, o la cadena `OVERLEAF_MONGO_URL` tiene un carácter especial no escapado en la contraseña.
* **Solución:** Valide la conexión directamente desde el host:
  ```bash
  mongosh "$OVERLEAF_MONGO_URL"
  ```
  Si el usuario no fue creado, vuelva a crearlo con `stratum db create <org> overleaf -e mongo`.

### Error: `Compilation timed out` en documentos con gráficos pesados
* **Causa:** El compilador superó el límite por defecto de 60 segundos.
* **Solución:** En el archivo `.env`, aumente la variable:
  ```ini
  OVERLEAF_COMPILE_TIMEOUT_SECONDS=180
  ```
  Y reinicie el contenedor con `docker compose up -d`.
