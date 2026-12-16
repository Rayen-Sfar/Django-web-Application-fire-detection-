# Déploiement

Les statuts ci-dessous reflètent les essais menés dans cette copie du dépôt le 16 décembre 2026. Un fichier de configuration présent n’est pas assimilé à un déploiement testé.

## Compose local : testé

Docker Desktop, Docker Compose, l’image Django, PostGIS, Redis, migrations, collectstatic, l’ASGI HTTP/WebSocket, les sondes et `/metrics` ont été exercés localement. Le profil de supervision n’a pas été démarré.

1. Préparer `.env` comme indiqué dans [INSTALLATION.md](INSTALLATION.md). Garder identiques les identifiants PostgreSQL `POSTGRES_*` et `DB_*`.
2. Démarrer les services :

```powershell
docker compose --env-file .env -f docker/docker-compose.yml config --quiet
docker compose --env-file .env -f docker/docker-compose.yml up --build -d
docker compose --env-file .env -f docker/docker-compose.yml ps -a
```

3. Attendre `db`, `redis` et `web` en état `healthy`, puis vérifier Django et la base :

```powershell
Invoke-WebRequest http://localhost:8000/healthz/ -UseBasicParsing
Invoke-WebRequest http://localhost:8000/readyz/ -UseBasicParsing
docker compose --env-file .env -f docker/docker-compose.yml exec -T db psql -U smartforgreen -d smartforgreen -c 'SELECT PostGIS_Full_Version();'
docker compose --env-file .env -f docker/docker-compose.yml exec -T redis redis-cli ping
```

Les réponses testées étaient `200` (`{"status":"ok"}` et `{"status":"ready"}`), PostGIS `3.5.2` sur PostgreSQL `16`, et Redis `PONG`.

4. Lancer les deux groupes de tests; Django découvre les tests d’applications par défaut, le dossier racine `tests/` est une cible explicite :

```powershell
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python manage.py test --verbosity 2
docker compose --env-file .env -f docker/docker-compose.yml exec -T web python manage.py test tests --verbosity 2
```

Les résultats observés sont 1 test applicatif et 4 tests healthcheck réussis. `/metrics` a répondu HTTP 200 et exposé des métriques Django, Python et processus. Un WebSocket ASGI a reçu et renvoyé un message via `/ws/mqtt/` avec TTN désactivé faute d’identifiants. Cela ne valide pas une connexion au broker TTN.

5. Arrêt sans supprimer les volumes :

```powershell
docker compose --env-file .env -f docker/docker-compose.yml down
```

Éviter `down --volumes` si la base ou les médias contiennent des données à conserver.

## Supervision Compose : non testée

Les services Prometheus, Grafana et cAdvisor sont sous le profil `monitoring`. Grafana requiert un `GRAFANA_ADMIN_PASSWORD` fort dans `.env`.

```powershell
docker compose --env-file .env -f docker/docker-compose.yml --profile monitoring up --build -d
```

Prometheus écoute sur `9090`, Grafana sur `3000`. Les endpoints de métriques Django ont été vérifiés, mais les dashboards, les métriques cAdvisor, les alertes et Grafana ne l’ont pas été. Aucune destination de notification Alertmanager n’est configurée.

## Kubernetes local : manifests non appliqués

Le contexte `docker-desktop` répondait avec EOF et timeout TLS à `kubectl get nodes`; les overlays du dépôt n’ont donc pas été déployés. Après avoir installé Kind ou Minikube et confirmé un cluster joignable :

```powershell
docker build -f docker/Dockerfile -t smartforgreen:dev .
kind create cluster --name smartforgreen
kind load docker-image smartforgreen:dev --name smartforgreen
Copy-Item k8s/base/secrets.env.example k8s/base/secrets.env
kubectl apply -k k8s/overlays/local
kubectl wait -n smartforgreen --for=condition=complete job/smartforgreen-migrate --timeout=10m
kubectl rollout status -n smartforgreen deployment/smartforgreen-web --timeout=5m
kubectl port-forward -n smartforgreen service/smartforgreen-web 8000:80
```

Si Minikube est choisi, remplacer la création/chargement Kind par `minikube start`, puis `minikube image load smartforgreen:dev`. Renseigner une clé Django et un mot de passe PostGIS local dans le fichier ignoré `k8s/base/secrets.env`. Le Service est testable par `port-forward` sans Ingress. L’Ingress `nginx` et le HPA nécessitent respectivement un contrôleur Ingress et Metrics Server installés au préalable.

## GitHub Actions, SonarQube et Trivy : non exécutés

Le workflow se trouve dans `.github/workflows/ci.yml`. Il doit être déclenché par un push/PR sur le dépôt GitHub; la copie de travail n’a pas de répertoire `.git`, donc aucun run GitHub n’a été déclenché ici.

Configurer les secrets/variables Sonar indiqués dans le workflow avant d’attendre l’analyse. Trivy est appelé dans Actions pour les sources et l’image; il n’a pas été exécuté localement car le binaire n’était pas installé. La publication GHCR/ECR n’a pas été testée.

Le job EKS est désactivé par défaut. Il ne peut être activé qu’après approbation explicite, ajout de `ENABLE_EKS_DEPLOY=true`, protection de l’environnement GitHub `production`, configuration OIDC/RBAC EKS et secrets. Le job ne crée pas de ressources AWS.

## AWS avec Terraform : aucune ressource créée

Le dossier `terraform/` contient le code VPC/EKS/ECR/RDS/S3, mais Terraform n’était pas installé. Il n’y a eu ni `terraform init`, ni `validate`, ni `plan`, ni `apply`. Aucune ressource AWS payante n’a été créée.

Après autorisation séparée et installation de Terraform/AWS CLI, le parcours de prévisualisation est :

```powershell
Copy-Item terraform/terraform.tfvars.example terraform/terraform.tfvars
# Remplacer le CIDR d’exemple par l’IP d’administration en /32.
Set-Location terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -out tfplan
terraform show tfplan
```

Relire et chiffrer le coût estimatif du plan avant toute décision. **Ne pas exécuter `terraform apply` sans autorisation explicite.** Les paramètres EKS, classe RDS, IP, domaine et certificat doivent être vérifiés pour la région cible.

L’overlay AWS suppose déjà l’accès au cluster EKS, le mot de passe RDS dans le processus de secrets, le bucket S3, l’ARN IAM IRSA, un certificat ACM, un domaine DNS et AWS Load Balancer Controller. Aucune de ces intégrations n’a été exercée.

## Ansible : playbooks non exécutés

Ansible n’était pas installé. Les playbooks configurent un cluster existant et ne créent pas d’infrastructure :

```bash
cd ansible
ansible-playbook configure-local.yml
ansible-playbook configure-aws.yml --extra-vars 'aws_region=eu-west-1 eks_cluster_name=smartforgreen-eks'
```

Le test réel d’un playbook attend un kubeconfig et des secrets préparés, et n’a pas été effectué.