# Commandes Smart For Green

Ce document distingue les commandes réellement exécutées pendant la validation de celles qui sont proposées pour les prochaines étapes. Les secrets éphémères utilisés pour les essais sont restés dans les variables d’environnement du terminal; aucun `.env` n’a été créé.

## Résultats réellement observés

| Commande / contrôle | Résultat |
|---|---|
| `docker desktop start` | Docker Desktop a démarré. |
| `docker info --format '{{.ServerVersion}}'` | Daemon Docker `28.5.1`. |
| `docker compose --env-file .env.example -f docker/docker-compose.yml config --quiet` | Code de sortie 0. |
| `docker compose --env-file .env.example -f docker/docker-compose.yml up --build -d` | Image construite; services `db`, `redis`, `web` démarrés. Le premier lancement a échoué ensuite sur des références statiques manquantes, corrigées ci-dessous. |
| `docker compose ... ps -a` | `db` et `redis` `healthy`; après correction Django `healthy`. |
| `docker compose ... exec -T db psql -U smartforgreen -d smartforgreen -tAc 'SELECT PostGIS_Full_Version();'` | PostGIS `3.5.2`, PostgreSQL `16`. |
| `docker compose ... exec -T redis redis-cli ping` | `PONG`. |
| `docker compose ... run --build --rm --no-deps --entrypoint python web manage.py collectstatic --noinput` | Réussi après correction des ressources CSS; `1155 static files copied`, `3083 post-processed`. Deux collisions de destination restent signalées pour `assets/css/styles.css` et `assets/css/8.jpg`. |
| `docker compose ... exec -T web python manage.py check` | Réussi avec l’avertissement GeoDjango `gis.W001`: GDAL `3.6.2` est inférieur à `3.9`. |
| `docker compose ... exec -T web python manage.py makemigrations --check --dry-run` | `No changes detected`. |
| `docker compose ... exec -T web python manage.py test --verbosity 2` | 1 test applicatif exécuté, réussi. |
| `docker compose ... run --build --rm --no-deps --entrypoint python web manage.py test tests --verbosity 2` | 4 tests healthcheck exécutés, réussis. |
| `Invoke-WebRequest http://localhost:8000/healthz/` | HTTP 200, `{"status":"ok"}`. |
| `Invoke-WebRequest http://localhost:8000/readyz/` | HTTP 200, `{"status":"ready"}`. |
| `Invoke-WebRequest http://localhost:8000/metrics` | HTTP 200; environ 23 Ko de métriques Prometheus, incluant `python_info`, `process_resident_memory_bytes` et `django_http_requests_*`. |
| Smoke test `WebsocketCommunicator` vers `/ws/mqtt/` | Connexion et échange réussis : `{'message': 'Data received', 'data': {'sensor': 'smoke'}}`. L’avertissement « TTN MQTT credentials are not configured » était attendu; le broker distant n’a pas été testé. |

Les points de suspension dans la table abrègent le préfixe Compose commun : `docker compose --env-file .env.example -f docker/docker-compose.yml`.

## Initialiser l’environnement local

Depuis la racine du dépôt, créer un fichier local ignoré par Git et y remplacer les valeurs d’exemple. `POSTGRES_USER` doit égaler `DB_USER`, et `POSTGRES_PASSWORD` doit égaler `DB_PASSWORD`.

```powershell
Copy-Item .env.example .env
python -c "import secrets; print(secrets.token_urlsafe(64))"
```

La seconde commande affiche une nouvelle clé Django dans le terminal; la renseigner manuellement dans `.env`. Générer également un mot de passe PostgreSQL et un mot de passe Grafana uniques. Ne pas transmettre ces valeurs dans une conversation ni les commiter.

## Compose

```powershell
docker compose --env-file .env -f docker/docker-compose.yml config --quiet
docker compose --env-file .env -f docker/docker-compose.yml up --build -d
docker compose --env-file .env -f docker/docker-compose.yml ps -a
docker compose --env-file .env -f docker/docker-compose.yml logs --tail 100 web
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python manage.py check
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python manage.py makemigrations --check --dry-run
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python manage.py migrate --noinput
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python manage.py test --verbosity 2
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python manage.py test tests --verbosity 2
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python manage.py createsuperuser
docker compose --env-file .env -f docker/docker-compose.yml exec -T db psql -U smartforgreen -d smartforgreen -c 'SELECT PostGIS_Full_Version();'
docker compose --env-file .env -f docker/docker-compose.yml exec -T redis redis-cli ping
```

Démarrer les outils de supervision Compose avec `--profile monitoring` :

```powershell
docker compose --env-file .env -f docker/docker-compose.yml --profile monitoring up --build -d
```

Cette commande Prometheus/Grafana/cAdvisor **n’a pas été exécutée** pendant la validation. Le moteur Docker et l’endpoint applicatif ont été testés; les dashboards et alertes de ces conteneurs ne sont donc pas encore déclarés fonctionnels.

## Tests Channels et WebSocket

Le smoke test Channels utilise la configuration Django et la couche Redis configurée par Compose. Depuis PowerShell, la forme suivante évite les problèmes de guillemets imbriqués :

```powershell
$code = @'
import asyncio, django, os
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'mymap.settings')
django.setup()
from channels.testing import WebsocketCommunicator
from mymap.asgi import application
async def smoke():
    communicator = WebsocketCommunicator(application, '/ws/mqtt/')
    connected, _ = await communicator.connect()
    assert connected
    await communicator.send_json_to({'sensor': 'smoke'})
    print(await communicator.receive_json_from(timeout=5))
    await communicator.disconnect()
asyncio.run(smoke())
'@
$encoded = [Convert]::ToBase64String([Text.Encoding]::UTF8.GetBytes($code))
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python -c "import base64; exec(base64.b64decode('$encoded'))"
```

Le message WebSocket est testé, mais l’authentification TTN/MQTT réelle demande des identifiants TTN valides et n’a pas été effectuée.

## Tests et validations non exécutés

Les outils `kind`, `minikube`, `terraform`, `ansible`, `helm`, `trivy` et `make` n’étaient pas disponibles. Le workflow GitHub Actions n’a pas été déclenché, faute d’accès à un événement GitHub depuis la copie locale. SonarQube n’a pas été configuré. Terraform n’a été ni initialisé ni validé; surtout, aucun `terraform apply` n’a été lancé et aucune ressource AWS n’a été créée.

Les commandes à utiliser une fois les outils installés sont détaillées dans [INSTALLATION.md](INSTALLATION.md), [DEPLOYMENT.md](DEPLOYMENT.md) et [TROUBLESHOOTING.md](TROUBLESHOOTING.md).