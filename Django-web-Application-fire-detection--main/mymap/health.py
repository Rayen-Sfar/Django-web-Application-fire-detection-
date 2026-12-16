from django.db import connection
from django.db.migrations.executor import MigrationExecutor
from django.http import JsonResponse


def healthz(request):
    return JsonResponse({'status': 'ok'})


def readyz(request):
    try:
        executor = MigrationExecutor(connection)
        pending_migrations = executor.migration_plan(executor.loader.graph.leaf_nodes())
    except Exception:
        return JsonResponse({'status': 'unavailable'}, status=503)
    if pending_migrations:
        return JsonResponse({'status': 'migrations_pending'}, status=503)
    return JsonResponse({'status': 'ready'})