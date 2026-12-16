#!/bin/sh
set -eu
export DJANGO_SETTINGS_MODULE="${DJANGO_SETTINGS_MODULE:-mymap.settings}"

if [ "${CREATE_POSTGIS_EXTENSION:-false}" = "true" ]; then
    python -c "from django.db import connection; cursor = connection.cursor(); cursor.execute('CREATE EXTENSION IF NOT EXISTS postgis'); cursor.close()"
fi

if [ "${DJANGO_MEDIA_ROOT:-}" = "/app/media" ] && [ -d /app/img ] && [ ! -e /app/media/.seeded ]; then
    cp -a /app/img/. /app/media/
    touch /app/media/.seeded
fi

if [ "${RUN_MIGRATIONS:-false}" = "true" ]; then
    python manage.py migrate --noinput
fi

python manage.py collectstatic --noinput
exec "$@"
