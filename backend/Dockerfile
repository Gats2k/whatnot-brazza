# ============================================================
# Stage 1 — Builder : installe les dépendances dans un venv
# ============================================================
FROM python:3.11-slim AS builder

WORKDIR /build

# Dépendances système nécessaires à la compilation
RUN apt-get update && apt-get install -y --no-install-recommends \
    build-essential \
    libpq-dev \
    && rm -rf /var/lib/apt/lists/*

# Crée un venv isolé pour les dépendances
RUN python -m venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

COPY requirements.txt .
RUN pip install --no-cache-dir --upgrade pip \
    && pip install --no-cache-dir -r requirements.txt

# ============================================================
# Stage 2 — Runtime : image légère sans outils de build
# ============================================================
FROM python:3.11-slim AS runtime

# Dépendances système minimales pour psycopg2 en runtime
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq5 \
    && rm -rf /var/lib/apt/lists/*

# Utilisateur non-root pour la sécurité
RUN useradd --create-home --shell /bin/bash appuser

WORKDIR /app

# Copie uniquement le venv depuis le stage builder
COPY --from=builder /opt/venv /opt/venv
ENV PATH="/opt/venv/bin:$PATH"

# Copie le code source
COPY --chown=appuser:appuser app/ ./app/

USER appuser

EXPOSE 8000

# Production : sans --reload
CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000", "--workers", "2"]
