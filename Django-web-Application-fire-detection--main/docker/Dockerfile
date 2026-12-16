FROM python:3.12-slim-bookworm AS builder

ENV PIP_DISABLE_PIP_VERSION_CHECK=1 \
    PIP_NO_CACHE_DIR=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends build-essential gdal-bin libgdal-dev libpq-dev \
    && rm -rf /var/lib/apt/lists/*

WORKDIR /build
COPY requirements.txt ./
RUN pip wheel --wheel-dir=/wheels "GDAL==$(gdal-config --version)" -r requirements.txt

FROM python:3.12-slim-bookworm AS runtime

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1 \
    PORT=8000

RUN apt-get update \
    && apt-get install -y --no-install-recommends gdal-bin libgdal32 libpq5 \
    && rm -rf /var/lib/apt/lists/* \
    && groupadd --system --gid 10001 app \
    && useradd --system --uid 10001 --gid app --home-dir /app app

WORKDIR /app
COPY --from=builder /wheels /wheels
RUN pip install --no-cache-dir /wheels/* \
    && rm -rf /wheels
COPY --chown=app:app manage.py ./
COPY --chown=app:app alerts ./alerts
COPY --chown=app:app authentification ./authentification
COPY --chown=app:app client ./client
COPY --chown=app:app home ./home
COPY --chown=app:app mymap ./mymap
COPY --chown=app:app superviseur ./superviseur
COPY --chown=app:app userAPI ./userAPI
COPY --chown=app:app tests ./tests
COPY --chown=app:app img ./img
COPY --chown=app:app docker/entrypoint.sh /usr/local/bin/entrypoint
RUN chmod 0555 /usr/local/bin/entrypoint \
    && mkdir -p /app/media /app/staticfiles \
    && chown app:app /app/media /app/staticfiles

USER app
EXPOSE 8000
HEALTHCHECK --interval=30s --timeout=5s --start-period=60s --retries=3 \
    CMD python -c "from urllib.request import urlopen; urlopen('http://127.0.0.1:8000/healthz/', timeout=3)" || exit 1

ENTRYPOINT ["/usr/local/bin/entrypoint"]
CMD ["daphne", "-b", "0.0.0.0", "-p", "8000", "mymap.asgi:application"]
