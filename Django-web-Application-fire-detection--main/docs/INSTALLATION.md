# Installation sous Windows

Ce guide prépare un poste Windows 10/11. L’application a été construite et démarrée dans Docker Desktop; Kind/Minikube, Terraform, Ansible, Helm, Trivy et Make n’étaient pas installés/validés dans le poste de test.

## 1. Windows et WSL 2

Ouvrir PowerShell en administrateur pour installer ou mettre à jour WSL, puis redémarrer Windows si l’installateur le demande :

```powershell
wsl --install
wsl --update
wsl --status
```

Docker Desktop demande le backend WSL 2. Vérifier que la virtualisation CPU est activée dans le BIOS/UEFI si Docker Desktop ne démarre pas.

## 2. Chocolatey

Chocolatey était disponible sur le poste de validation; `winget` ne l’était pas. Si Chocolatey manque, suivre son installation officielle depuis <https://chocolatey.org/install> dans PowerShell administrateur, puis ouvrir une nouvelle console.

Installer Docker Desktop :

```powershell
choco install docker-desktop -y
```

Après l’installation, démarrer Docker Desktop puis vérifier :

```powershell
docker desktop start
docker info --format '{{.ServerVersion}}'
docker compose version
```

Résultat observé pendant la validation : Docker Engine `28.5.1` et Docker Compose v2. Le premier démarrage a téléchargé PostGIS et Redis, puis construit l’image Django.

## 3. Python

Python n’est pas requis pour lancer Compose, mais Python 3.12 est la version utilisée par l’image et GitHub Actions. Installer Python 3.12 depuis <https://www.python.org/downloads/> ou, si cette version est encore proposée par Chocolatey :

```powershell
choco install python --version=3.12.10 -y
py -3.12 --version
```

Pour exécuter Django hors conteneur sur Windows, GDAL, PROJ et les DLL doivent être compatibles avec la version de Python. La voie recommandée est un environnement Conda/Miniforge avec GDAL depuis `conda-forge`, puis `python -m pip install -r requirements.txt`. Ce mode natif Windows n’a pas été validé; privilégier Compose pour obtenir les bibliothèques géospatiales Linux testées.

## 4. Kubernetes local

Docker Desktop fournit `kubectl` sur le poste testé, mais son API locale ne répondait pas (`EOF`/timeout TLS). Installer les outils à part si nécessaire :

```powershell
choco install kubernetes-cli -y
choco install kind -y
```

Ou choisir Minikube :

```powershell
choco install minikube -y
```

Vérifier ensuite le client et le cluster sélectionné :

```powershell
kubectl version --client
kubectl config current-context
kubectl cluster-info
```

Le dépôt peut utiliser Kind **ou** Minikube; ne pas créer un cluster si un contexte local contrôlé est déjà actif.

## 5. Terraform, Helm, Trivy et Make

Ces outils n’étaient pas installés sur le poste testé. Avec Chocolatey :

```powershell
choco install terraform -y
choco install kubernetes-helm -y
choco install trivy -y
choco install make -y
```

Vérifier leurs versions avant utilisation :

```powershell
terraform version
helm version
trivy --version
make --version
```

Les identifiants de paquets Chocolatey et les versions publiées peuvent évoluer; vérifier la page du paquet si Chocolatey ne trouve pas un identifiant. Le Makefile est écrit pour GNU Make et utilise Docker Compose, kubectl, Terraform et Ansible selon la cible.

## 6. Ansible et AWS CLI

Ansible n’est pas officiellement natif Windows. Installer Ubuntu sous WSL puis Ansible dans la distribution :

```powershell
wsl --install -d Ubuntu
```

Dans le shell Ubuntu :

```bash
sudo apt update
sudo apt install -y ansible
ansible --version
```

Installer AWS CLI depuis la page officielle Windows : <https://docs.aws.amazon.com/cli/latest/userguide/getting-started-install.html>, puis vérifier `aws --version`. La validation de ce dépôt n’a pas utilisé de credentials AWS et n’a créé aucune ressource cloud.

## 7. Secrets locaux

À la racine du dépôt, ne jamais utiliser les valeurs de remplacement comme secrets de production. Créer un `.env` local ignoré par Git :

```powershell
Copy-Item .env.example .env
python -c "import secrets; print(secrets.token_urlsafe(64))"
```

Créer des mots de passe distincts, puis renseigner `.env`. Pour Compose, `POSTGRES_USER` doit égaler `DB_USER`, et `POSTGRES_PASSWORD` doit égaler `DB_PASSWORD`. Si un volume PostgreSQL existe déjà, changer seulement `.env` ne change pas le mot de passe conservé dans la base.

Ne pas copier les secrets du poste de validation : ils sont éphémères et ne sont pas fournis dans le dépôt.