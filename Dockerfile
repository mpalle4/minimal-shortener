# ---- builder: install production deps into an isolated venv ----
FROM python:3.12-slim AS builder

WORKDIR /app

RUN python -m venv /venv
ENV PATH="/venv/bin:$PATH"

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

# ---- test: add dev deps, copy source, run the test suite ----
FROM builder AS test

COPY requirements-dev.txt .
RUN pip install --no-cache-dir -r requirements-dev.txt

COPY . .
RUN python -m pytest -q

# ---- runtime: lean image with only what is needed to run ----
FROM python:3.12-slim AS runtime

WORKDIR /app

# Usuario sin privilegios: la imagen base corre como root por defecto
RUN useradd --system --no-create-home --uid 10001 appuser

COPY --from=builder /venv /venv
ENV PATH="/venv/bin:$PATH"

# root sigue siendo el dueño del código, así appuser no puede modificarlo
COPY main.py .

# Versión que la app informa en sus métricas; la completa el pipeline de release
ARG APP_VERSION=dev
ENV APP_VERSION=$APP_VERSION

USER appuser

EXPOSE 8000
CMD ["uvicorn", "main:app", "--host", "0.0.0.0", "--port", "8000"]
