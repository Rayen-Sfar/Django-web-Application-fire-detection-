# Dépannage

## `web` redémarre avec une erreur de mot de passe PostgreSQL

Symptôme dans les logs : `password authentication failed for user "smartforgreen"`.

La variable `POSTGRES_PASSWORD` initialise le volume uniquement à sa première création. Changer ensuite `.env` ou une variable PowerShell ne modifie pas le rôle déjà stocké dans PostgreSQL. Vérifier les valeurs `POSTGRES_USER`/`DB_USER` et `POSTGRES_PASSWORD`/`DB_PASSWORD`, puis :

- Si la base ne contient rien à conserver, recréer volontairement le volume uniquement après sauvegarde/confirmation.
- Si des données existent, conserver le volume et modifier le mot de passe du rôle depuis un compte PostgreSQL autorisé, puis recréer uniquement le service `web`.

Ne pas utiliser `docker compose down --volumes` pour contourner ce problème sur une base à conserver. En validation, l’accès local au rôle postgres a permis une rotation non destructive avec `ALTER ROLE`; le volume n’a pas été supprimé.

## `GET /healthz/` ou toutes les routes retournent HTTP 500

Un démarrage observé retournait `Settings object has no attribute ROOT_URLCONF`. La cause était l’absence de `ROOT_URLCONF = 'mymap.urls'` dans les settings; la ligne a été restaurée. Vérifier que l’image a été reconstruite depuis le code courant :

```powershell
docker compose --env-file .env -f docker/docker-compose.yml up --build -d
docker compose --env-file .env -f docker/docker-compose.yml logs --tail 100 web
```

Après cette correction, `/healthz/` et `/readyz/` ont répondu 200.

## `collectstatic` échoue avec `WhiteNoise MissingFileError`

WhiteNoise `CompressedManifestStaticFilesStorage` vérifie les URL relatives CSS/JS. Les échecs réellement rencontrés et corrigés étaient :

- `client/static/assets/css/core/libs.min.css` référençait des images Leaflet absentes de son dossier relatif; les images Leaflet déjà présentes ont été copiées sous le chemin attendu.
- `home/static/home/css/owl.theme.css` référençait `AjaxLoader.gif`, absent du dépôt; la référence d’arrière-plan a été supprimée en conservant la hauteur réservée.
- `home/static/home/css/style.css` référençait `bg-02.jpg`, absent; le fond `bg-01.jpg` présent est utilisé à la place.
- `client/static/assets/vendor/moment.min.js` référençait une source map absente; une source map minimale vide est ajoutée pour satisfaire la collecte.

Après correction, `collectstatic` a copié 1 155 fichiers et post-traité 3 083 fichiers. Si une nouvelle référence échoue, retrouver le CSS/JS nommé dans le traceback, résoudre son URL relativement au fichier concerné et vérifier que l’asset existe dans `app/static/` ou dans un répertoire `static/` d’app.

Deux avertissements subsistent : `assets/css/styles.css` et `assets/css/8.jpg` ont plusieurs sources qui se disputent la même destination. La collecte réussit, mais il faudra renommer ou dédupliquer ces assets avant de garantir quelle copie est servie.

## Tests du dossier `tests/` : `ModuleNotFoundError`

Au premier essai, le test applicatif a réussi, mais `manage.py test tests` échouait car le Dockerfile ne copiait pas le dossier racine `tests/`. Le Dockerfile copie maintenant ce dossier. Reconstruire l’image puis lancer :

```powershell
docker compose --env-file .env -f docker/docker-compose.yml run --build --rm --no-deps --entrypoint python web manage.py test tests --verbosity 2
```

La validation a ensuite trouvé et réussi les quatre tests de healthcheck. L’exécution Django générale a trouvé et réussi le test d’accès anonyme à l’alerte.

## Avertissement `gis.W001` pour GDAL

Le conteneur testé utilise GDAL `3.6.2`; Django avertit que cette version ne bloque pas certains accès fichiers/réseau potentiellement malveillants. Le warning ne bloque pas le démarrage ni les tests, mais signale une dette de sécurité. Faire évoluer ensemble l’image système, GDAL Python et les dépendances PostGIS vers GDAL `3.9+`, puis reconstruire et refaire `manage.py check` et les tests GeoDjango. Ne pas supprimer le warning sans mettre réellement à niveau GDAL.

## `/metrics` répond mais Grafana reste vide

L’endpoint Django `/metrics` a été interrogé et renvoie des séries Django/Python. Le profil de supervision Compose et le chart Kubernetes ne sont pas validés. Vérifier que Prometheus scrape `web:8000/metrics`, que le profil `monitoring` est actif et que Grafana utilise le datasource Prometheus provisionné. cAdvisor demande des accès privilégiés au daemon local. Aucun de ces dashboards n’a été vérifié visuellement pendant la validation.

## WebSocket fonctionne, mais pas de données TTN

Le chemin `/ws/mqtt/` a été testé en local et le message applicatif a été renvoyé via Channels/Redis. Sans `TTN_MQTT_USERNAME` et `TTN_MQTT_API_KEY`, le consumer accepte le WebSocket mais désactive les mises à jour live. Utiliser des credentials TTN renouvelés et un `TTN_MQTT_TOPIC` correct. La connexion TLS au broker TTN n’a pas été testée dans cette validation.

## `kubectl` retourne EOF ou timeout TLS

Le contexte local rapportait `docker-desktop`, mais l’API Kubernetes `https://127.0.0.1:59524` échouait avec EOF/timeout. Vérifier que Kubernetes est activé dans Docker Desktop ou démarrer explicitement un cluster Kind/Minikube, puis confirmer `kubectl cluster-info` avant `kubectl apply -k`. Aucun overlay de ce dépôt n’a été appliqué.

## PowerShell ne trouve pas `winget`

Sur le poste testé, `winget` était absent; Chocolatey était disponible. Utiliser Chocolatey pour les outils listés dans [INSTALLATION.md](INSTALLATION.md), ou installer/activer App Installer depuis Microsoft Store. Fermer et rouvrir PowerShell après installation avant de vérifier `Get-Command`.

## Terraform, Ansible, Trivy ou Helm introuvable

Ces outils n’étaient pas disponibles sur la machine de validation. Installer les outils via les instructions Windows, rouvrir le terminal, puis vérifier leur version. Terraform et Ansible ne sont pas requis pour Compose. **Ne pas appliquer Terraform** pendant un simple contrôle de fichiers; aucun plan de coût ou accès AWS n’a été utilisé ici.