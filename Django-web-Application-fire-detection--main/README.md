# Smart For Green

Application Django de surveillance des parcelles agricoles et de détection incendie, avec PostGIS, API REST, WebSocket/Channels et ingestion MQTT The Things Network.

## Architecture

```mermaid
flowchart LR
	Dev[Développeur] --> Actions[GitHub Actions]
	Actions --> Tests[Checks Django et tests]
	Tests --> Quality[SonarQube optionnel]
	Quality --> Trivy[Trivy]
	Trivy --> Image[Image Docker]
	Image --> Registry[GHCR et ECR optionnel]
	Registry --> K8s[Kubernetes / EKS]
	K8s --> Metrics[Prometheus]
	Metrics --> Grafana[Grafana et alertes]
	Terraform[Terraform] --> AWS[AWS VPC, EKS, ECR, RDS, S3]
	Ansible[Ansible] --> K8s
	TTN[The Things Network MQTT] --> K8s
```

Le dépôt contient les configurations de déploiement, mais aucun déploiement AWS n’est lancé automatiquement depuis un poste local. Terraform ne crée rien tant que `terraform apply` n’est pas exécuté explicitement.

## Prérequis

- Docker Desktop et Docker Compose v2 pour le lancement local
- Python 3.12 et GDAL correspondant à la bibliothèque système pour les tests hors conteneur
- `kubectl` et Kind ou Minikube pour Kubernetes local
- Terraform 1.6+, AWS CLI et Ansible pour le parcours AWS
- Helm pour le monitoring Kubernetes

## Lancement avec Compose

À la racine du dépôt, initialiser un fichier `.env` local à partir du modèle, générer une clé Django et remplacer tous les mots de passe de démonstration. `POSTGRES_USER` doit correspondre à `DB_USER`, et `POSTGRES_PASSWORD` à `DB_PASSWORD`.

```powershell
Copy-Item .env.example .env
python -c "import secrets; print(secrets.token_urlsafe(64))"
```

Renseigner ensuite les identifiants TTN et SMTP dans `.env` si ces intégrations sont nécessaires. Ils ne doivent jamais être commités.

```powershell
docker compose --env-file .env -f docker/docker-compose.yml up --build -d
docker compose --env-file .env -f docker/docker-compose.yml exec web python manage.py createsuperuser
```

L’application est disponible sur `http://localhost:8000`. Les migrations sont appliquées au démarrage Compose, les médias sont persistés dans un volume et Redis porte le channel layer partagé. Les endpoints de santé sont `/healthz/` et `/readyz/`; `/metrics` expose les métriques Prometheus.

Lancer les tests Django dans l’environnement PostGIS :

```powershell
docker compose --env-file .env -f docker/docker-compose.yml run --rm web python manage.py test
docker compose --env-file .env -f docker/docker-compose.yml run --rm web python manage.py test tests
```

Pour activer la supervision locale, ajouter `--profile monitoring` à `up`. Prometheus est sur le port `9090` et Grafana sur `3000`; le mot de passe admin est `GRAFANA_ADMIN_PASSWORD`. cAdvisor nécessite des accès privilégiés au moteur Docker et est réservé au profil local.

## Kubernetes local

Construire puis charger l’image dans Kind ou Minikube :

```powershell
docker build -f docker/Dockerfile -t smartforgreen:dev .
kind load docker-image smartforgreen:dev
```

Pour Minikube, utiliser `minikube image load smartforgreen:dev`. Créer `k8s/base/secrets.env` depuis son exemple ignoré par Git, puis renseigner une clé Django et un mot de passe PostGIS local. L’overlay local configure PostGIS, Redis et un PVC de médias.

```powershell
Copy-Item k8s/base/secrets.env.example k8s/base/secrets.env
kubectl apply -k k8s/overlays/local
kubectl wait -n smartforgreen --for=condition=complete job/smartforgreen-migrate --timeout=10m
kubectl port-forward -n smartforgreen service/smartforgreen-web 8000:80
```

L’accès ci-dessus ne requiert pas d’Ingress. Pour tester HPA, installer également Metrics Server dans le cluster. L’Ingress local utilise la classe `nginx`; activer le module Ingress de Minikube ou installer un contrôleur compatible Kind.

## CI/CD et qualité

`.github/workflows/ci.yml` exécute les checks Django, vérifie les migrations, lance les tests, scanne les sources et l’image avec Trivy, puis publie sur GHCR après un push sur `main` ou un tag `v*`. Rendre le package GHCR public pour les clusters qui ne disposent pas d’un `imagePullSecret`.

SonarQube est activé si les éléments suivants sont configurés dans GitHub : secret `SONAR_TOKEN`, variables `SONAR_HOST_URL` et `SONAR_PROJECT_KEY`. La publication optionnelle vers ECR utilise GitHub OIDC : variables `AWS_ROLE_ARN`, `AWS_REGION` et, facultativement, `ECR_REPOSITORY`; le rôle IAM doit autoriser l’écriture dans le dépôt ECR et faire confiance au workflow de ce dépôt.

Le job de déploiement EKS est désactivé par défaut. Pour l’activer après préparation de l’infrastructure, définir `ENABLE_EKS_DEPLOY=true`, utiliser un environnement GitHub `production` protégé par approbation, et configurer les variables `EKS_CLUSTER_NAME`, `APP_DOMAIN`, `ACM_CERTIFICATE_ARN` et `MEDIA_ROLE_ARN` en plus des variables OIDC. Ajouter dans les secrets de cet environnement `DJANGO_SECRET_KEY`, `DB_PASSWORD`, `DB_HOST`, `AWS_STORAGE_BUCKET_NAME`, `TTN_MQTT_USERNAME`, `TTN_MQTT_API_KEY`, `TTN_MQTT_TOPIC`, `EMAIL_HOST_USER`, `EMAIL_HOST_PASSWORD` et `DEFAULT_FROM_EMAIL`. Le rôle OIDC doit aussi disposer d’un accès EKS (access entry/RBAC). Les rôles du contrôleur ALB et du média S3 restent distincts.

## Terraform AWS

Le code sous `terraform/` décrit le VPC, EKS, ECR, RDS PostgreSQL privé et le bucket S3 chiffré. Les valeurs par défaut au 16 décembre 2026 sont EKS `1.37` (support standard AWS) et RDS PostgreSQL `17.12` (PostGIS disponible). L’architecture évite une NAT Gateway : les nœuds EKS sont dans des sous-réseaux publics avec IP publique, tandis que RDS reste privé et n’accepte que le trafic des CIDR des sous-réseaux workers. RDS est mono-AZ, chiffré, sauvegardé 7 jours et protégé contre la suppression. Le mot de passe maître est géré par Secrets Manager.

```powershell
Copy-Item terraform/terraform.tfvars.example terraform/terraform.tfvars
Set-Location terraform
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan -out tfplan
terraform show tfplan
```

Remplacer impérativement le CIDR d’exemple par l’IP publique d’administration en `/32`. Vérifier les versions EKS et les classes RDS disponibles dans la région avant le plan. Le plan et surtout `apply` peuvent engager des coûts continus (cluster EKS, EC2, RDS, ALB, stockage et transfert). **Aucune ressource AWS n’a été créée dans le cadre de ce travail. Ne pas exécuter `terraform apply` sans autorisation explicite et estimation préalable.**

Après provisionnement autorisé, préparer le fichier local ignoré `k8s/base/secrets.env` à partir du modèle : utiliser le endpoint RDS, le mot de passe récupéré selon le processus interne depuis Secrets Manager, le nom du bucket média et les secrets applicatifs. Ne pas afficher ni commiter ces valeurs. Configurer le certificat ACM, le domaine et l’ARN IRSA dans `k8s/overlays/aws/` avant le déploiement. Installer le contrôleur AWS Load Balancer Controller avec son rôle IAM dédié, puis appliquer l’overlay AWS.

```powershell
kubectl apply -k k8s/overlays/aws
kubectl wait -n smartforgreen --for=condition=complete job/smartforgreen-migrate --timeout=10m
```

## Ansible

Les playbooks configurent un cluster existant; ils ne créent ni cluster AWS ni serveur. Le poste d’exécution doit déjà disposer de `kubectl`, et le kubeconfig doit pointer vers le cluster voulu.

```sh
cd ansible
ansible-playbook configure-local.yml
ansible-playbook configure-aws.yml --extra-vars 'aws_region=eu-west-1 eks_cluster_name=smartforgreen-eks'
```

Le playbook AWS suppose que l’accès EKS, les secrets, le certificat, l’Ingress Controller et les autorisations IAM sont déjà préparés.

## Monitoring

Le profil Compose fournit Prometheus, Grafana et cAdvisor, avec un dashboard applicatif/conteneurs et des règles d’alerte de disponibilité et de mémoire. Les règles sont évaluées par Prometheus; aucun destinataire e-mail ou webhook n’est configuré par défaut. Ajouter un receiver Alertmanager et ses secrets avant d’attendre des notifications.

Pour le cluster, `monitoring/kubernetes/kube-prometheus-values.yaml` configure kube-prometheus-stack, Prometheus, Grafana, Alertmanager, Node Exporter et kube-state-metrics. Créer le Secret Grafana depuis le modèle, installer le chart sous le nom `observability`, puis appliquer les ressources applicatives et dashboard :

```powershell
Copy-Item monitoring/grafana/k8s-secret.env.example monitoring/grafana/k8s-secret.env
kubectl create namespace monitoring --dry-run=client -o yaml | kubectl apply -f -
kubectl create secret generic smartforgreen-grafana -n monitoring --from-env-file=monitoring/grafana/k8s-secret.env
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts
helm repo update
helm upgrade --install observability prometheus-community/kube-prometheus-stack -n monitoring --create-namespace -f monitoring/kubernetes/kube-prometheus-values.yaml
kubectl apply -k k8s/monitoring
```

Les CRD du chart doivent être disponibles avant la dernière commande.

## Sécurité et limites de l’audit

- Des clés d’application, SMTP, MQTT et des identifiants de démonstration étaient présents en clair dans la copie source. Ils ont été retirés des fichiers actifs et remplacés par des variables d’environnement. **Révoquer et renouveler toutes ces valeurs immédiatement**; les remplacer localement ne purge pas l’historique GitHub.
- Le dossier de travail fourni ne contient pas de métadonnées `.git`; l’historique distant n’a donc pas pu être réécrit ni audité. Après rotation, purger les secrets de l’historique du dépôt distant et vérifier les forks/logs concernés.
- Les permissions DRF sont maintenant authentifiées par défaut, avec connexion publique explicite; la route d’alerte qui renvoie les coordonnées exige une session client.
- TTN MQTT est désactivé sans credentials, utilise TLS et un topic configurable. Configurer `TTN_MQTT_TOPIC` si le topic réel diffère de `v3/<application-id>@ttn/devices/+/up`.
- Les notifications d’alerte, le contrôleur ALB, le certificat ACM et les rôles IAM GitHub/Load Balancer doivent être raccordés à l’environnement cible.

## État des validations

La syntaxe Python des modules modifiés a été compilée et la configuration Compose a été résolue avec `docker compose config`. Les erreurs de diagnostic VS Code sur les manifests Kubernetes consultés sont nulles. Les tests Django, le build Docker, les scans Trivy/Sonar, la validation Kustomize/Helm/Terraform, le déploiement Kubernetes et tout accès AWS restent à exécuter dans un environnement équipé. Le daemon Docker n’était pas démarré et les outils Kind, Minikube, Terraform et Ansible n’étaient pas disponibles lors de l’audit.
diagramme de cas d'utilisation global

<img width="665" height="795" alt="stage été2024" src="https://github.com/user-attachments/assets/74646a3d-34ad-4ab7-94df-d261c33b30e1" />

<img width="500" height="500" alt="stage1" src="https://github.com/user-attachments/assets/a40616b7-ccee-4313-846c-6ed68310f94e" />  <img width="500" height="500" alt="1" src="https://github.com/user-attachments/assets/cb670f74-113b-4492-9327-6b489f33db82" />

<img width="500" height="500" alt="2" src="https://github.com/user-attachments/assets/1146d72e-7f7a-44b8-bdf4-969bdeeba09e" />   <img width="500" height="500" alt="3" src="https://github.com/user-attachments/assets/54248ac6-2606-45c4-b4ce-e3bc3eaafa3c" />
<img width="500" height="500" alt="4" src="https://github.com/user-attachments/assets/4ff0105b-d0d3-49f7-aa15-7c10f0beb690" />   <img width="500" height="500" alt="5" src="https://github.com/user-attachments/assets/2776bea0-5ce3-49c7-850c-fea97de617d7" />

<img width="500" height="500" alt="8" src="https://github.com/user-attachments/assets/b646e888-7011-4881-8d38-1abf4ac041c3" />   <img width="500" height="500" alt="7" src="https://github.com/user-attachments/assets/f3785ed6-e727-4715-80c3-7f64b3674c0d" /> 
<img width="500" height="500" alt="6" src="https://github.com/user-attachments/assets/d630295e-d6ca-43fe-92de-bafa989ee1b3" />
