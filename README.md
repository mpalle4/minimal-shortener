# Minimal URL Shortener

Este repositorio contiene un servicio minimalista de acortador de URL construido con FastAPI y Redis.

## Descripción

- `main.py` define una API con rutas principales:
  - `POST /shorten`: acorta una URL válida y la guarda en Redis.
  - `GET /{short_code}`: redirige a la URL original asociada con el código corto.
  - `GET /metrics`: expone métricas Prometheus.
  - `GET /health`: healthcheck de la aplicación y Redis.
- El servicio usa Redis para almacenar la relación `short_code -> url`.
- El código corto se genera con 6 caracteres alfanuméricos.

## Requisitos

- Python 3.12+
- Redis
- Docker y Docker Compose
- `pip` para instalar dependencias

## Dependencias

Instala las dependencias de la aplicación:

```bash
pip install -r requirements.txt
```

Instala dependencias de desarrollo para ejecutar los tests:

```bash
pip install -r requirements-dev.txt
```

## Variables de entorno

Copia `.env.example` a `.env` y ajusta los valores antes de iniciar los servicios:

```bash
cp .env.example .env
```

| Variable | Descripción | Valor por defecto |
|---|---|---|
| `REDIS_URL` | URL de conexión a Redis (construida automáticamente en Compose) | `redis://localhost:6379` |
| `REDIS_PASSWORD` | Contraseña de autenticación de Redis | — |
| `GF_ADMIN_PASSWORD` | Contraseña del usuario `admin` de Grafana | — |
| `METRICS_TOKEN` | Token Bearer para acceder a `/metrics` (Prometheus lo usa automáticamente en Compose) | — |

> **Nunca commits el archivo `.env` con credenciales reales.** Está incluido en `.gitignore`. Para CI/CD, define estas variables como secretos en tu plataforma (p. ej. GitHub Actions Secrets).

## Observabilidad

### Endpoints disponibles

- `GET /metrics`: métricas Prometheus.
- `GET /health`: healthcheck de la aplicación y conexión a Redis.

### Métricas expuestas

- `http_requests_total`
- `http_request_duration_seconds`
- `http_error_responses_total`
- `http_exceptions_total`
- `redis_errors_total`
- `app_info`
- métricas de proceso y plataforma de Prometheus.

## Arquitectura de observabilidad

1. `app` sirve la API y un endpoint `/metrics` para métricas de aplicación.
2. `redis-exporter` expone métricas específicas de Redis.
3. `node-exporter` recopila métricas del sistema de contenedor.
4. `prometheus` recolecta todas las métricas y las guarda.
5. `grafana` consume Prometheus para mostrar dashboards.

## Estructura recomendada de carpetas

```text
.
├── Dockerfile
├── docker-compose.yml
├── main.py
├── README.md
├── requirements.txt
├── requirements-dev.txt
├── prometheus/
│   └── prometheus.yml
├── alloy/
│   └── config.alloy
├── grafana/
│   ├── dashboards/
│   │   └── url_shortener_dashboard.json
│   └── provisioning/
│       ├── dashboards/
│       │   └── dashboard.yml
│       └── datasources/
│           └── datasource.yml
└── tests/
    └── test_main.py
```

## Ejecución con Docker Compose

Arranca todos los servicios:

```bash
docker-compose up --build
```

Accede a:

- App: `http://localhost:8080`
- Prometheus: `http://localhost:9090`
- Grafana: `http://localhost:3000` (user: `admin`, password: valor de `GF_ADMIN_PASSWORD` en `.env`)

## Prometheus

Prometheus se configura en `prometheus/prometheus.yml` para scrapear:

- `app:8000` (`/metrics`)
- `redis-exporter:9121`
- `node-exporter:9100`

## Grafana

Grafana se configura con un datasource Prometheus y el dashboard provisionado en `grafana/dashboards/url_shortener_dashboard.json`.

## Grafana Cloud

Además del Grafana local, las métricas se pueden mandar a Grafana Cloud con el agente [Grafana Alloy](https://grafana.com/docs/alloy/latest/) (`alloy/config.alloy`). Alloy lee los mismos tres targets que Prometheus (el app con el token Bearer) y los envía por `remote_write` al Prometheus hospedado del stack.

1. En Grafana Cloud: **My Account → tu stack → Prometheus → Details**. Ahí están la URL de *Remote Write* y el *Username / Instance ID*. Generá un token con permiso `metrics:write`.
2. Completá en `.env`:

   | Variable | Valor |
   |---|---|
   | `GRAFANA_CLOUD_PROM_URL` | URL de remote write (termina en `/api/prom/push`) |
   | `GRAFANA_CLOUD_PROM_USER` | Username / Instance ID (número) |
   | `GRAFANA_CLOUD_API_TOKEN` | Token `glc_...` |

3. Levantá el stack con el perfil `cloud`:

   ```bash
   docker compose --profile cloud up -d --build
   ```

4. En Grafana Cloud: **Dashboards → New → Import** y subí `grafana/dashboards/url_shortener_dashboard.json`. Los paneles usan el datasource Prometheus por defecto del stack.

Sin `--profile cloud`, Alloy no arranca y el stack local queda igual. El estado de Alloy se ve en `http://localhost:12345`.

## Pruebas

Ejecuta los tests con:

```bash
pytest
```

## Release y despliegue

Al pushear un tag `vX.Y.Z`, el workflow `release.yml`:

1. Ejecuta los tests.
2. Construye la imagen y la publica en Docker Hub con el tag `X.Y.Z` (además de `latest`).
3. Crea el release en GitHub.
4. Llama al deploy hook de Render indicando la imagen `X.Y.Z` mediante el parámetro `imgURL`.

Secrets necesarios en GitHub Actions: `DOCKERHUB_USERNAME`, `DOCKERHUB_TOKEN` y `RENDER_DEPLOY_HOOK_URL`.

La imagen configurada en el servicio de Render debe ser `docker.io/<DOCKERHUB_USERNAME>/url-shortener`: el hook solo permite cambiar el tag.

## Buenas prácticas

- Usa `docker-compose up --build` en entornos de desarrollo.
- Para producción, añade volúmenes persistentes y seguridad a Grafana.
- Habilita alertas en Prometheus cuando las métricas de errores o tiempo de respuesta excedan umbrales.
- Mantén `/health` y `/metrics` accesibles solo para sistemas de monitoreo.
- Controla la cardinalidad de las métricas en endpoints dinámicos.
