ENV_FILE ?= .env
COMPOSE = docker compose --env-file $(ENV_FILE) -f docker/docker-compose.yml
KIND_CLUSTER ?= smartforgreen

.PHONY: help compose-config up down status logs check migrations-check migrate test test-app test-health collectstatic health db-postgis redis-ping metrics monitoring-up monitoring-down docker-build kind-create kind-load minikube-load k8s-apply k8s-wait k8s-port-forward helm-monitoring tf-init tf-fmt tf-validate tf-plan ansible-local ansible-aws

help:
	@echo "Compose: up down status logs check migrations-check migrate test collectstatic health db-postgis redis-ping metrics monitoring-up"
	@echo "Kubernetes: docker-build kind-create kind-load minikube-load k8s-apply k8s-wait k8s-port-forward"
	@echo "AWS (read-only plan): tf-init tf-fmt tf-validate tf-plan"
	@echo "Ansible: ansible-local ansible-aws"

compose-config:
	$(COMPOSE) config --quiet

up:
	$(COMPOSE) up --build -d

down:
	$(COMPOSE) down

status:
	$(COMPOSE) ps -a

logs:
	$(COMPOSE) logs --tail=100 -f web

check:
	$(COMPOSE) exec -T web python manage.py check

migrations-check:
	$(COMPOSE) exec -T web python manage.py makemigrations --check --dry-run

migrate:
	$(COMPOSE) exec -T web python manage.py migrate --noinput

test-app:
	$(COMPOSE) exec -T web python manage.py test --verbosity 2

test-health:
	$(COMPOSE) exec -T web python manage.py test tests --verbosity 2

test: test-app test-health

collectstatic:
	$(COMPOSE) exec -T web python manage.py collectstatic --noinput

health:
	curl.exe --fail --silent --show-error http://localhost:8000/healthz/
	curl.exe --fail --silent --show-error http://localhost:8000/readyz/

db-postgis:
	$(COMPOSE) exec -T db psql -U smartforgreen -d smartforgreen -c 'SELECT PostGIS_Full_Version();'

redis-ping:
	$(COMPOSE) exec -T redis redis-cli ping

metrics:
	curl.exe --fail --silent --show-error http://localhost:8000/metrics | findstr /C:"python_info" /C:"django_http_requests"

monitoring-up:
	$(COMPOSE) --profile monitoring up --build -d

monitoring-down:
	$(COMPOSE) --profile monitoring down

docker-build:
	docker build -f docker/Dockerfile -t smartforgreen:dev .

kind-create:
	kind create cluster --name $(KIND_CLUSTER)

kind-load: docker-build
	kind load docker-image smartforgreen:dev --name $(KIND_CLUSTER)

minikube-load: docker-build
	minikube image load smartforgreen:dev

k8s-apply:
	kubectl apply -k k8s/overlays/local

k8s-wait:
	kubectl wait -n smartforgreen --for=condition=complete job/smartforgreen-migrate --timeout=10m
	kubectl rollout status -n smartforgreen deployment/smartforgreen-web --timeout=5m

k8s-port-forward:
	kubectl port-forward -n smartforgreen service/smartforgreen-web 8000:80

helm-monitoring:
	helm upgrade --install observability prometheus-community/kube-prometheus-stack -n monitoring --create-namespace -f monitoring/kubernetes/kube-prometheus-values.yaml

# Terraform plan is read-only with respect to resource creation; never run apply without approval.
tf-init:
	terraform -chdir=terraform init

tf-fmt:
	terraform -chdir=terraform fmt -check -recursive

tf-validate:
	terraform -chdir=terraform validate

tf-plan:
	terraform -chdir=terraform plan -out=tfplan

ansible-local:
	ansible-playbook -i ansible/inventory.ini ansible/configure-local.yml

ansible-aws:
	ansible-playbook -i ansible/inventory.ini ansible/configure-aws.yml --extra-vars "aws_region=eu-west-1 eks_cluster_name=smartforgreen-eks"
