IMAGE ?= ghcr.io/aldicovo/gitops-starter
TAG   ?= dev
CHART := charts/sample-app

.PHONY: run build lint template up down

run:            ## Run the app locally on :8080
	cd app && go run .

build:          ## Build the container image
	docker build -t $(IMAGE):$(TAG) app

lint:           ## Lint the Helm chart for every environment
	@for env in staging production; do \
	  helm lint $(CHART) -f environments/$$env/values.yaml || exit 1; \
	done

template:       ## Render manifests (ENV=staging|production)
	helm template sample-app $(CHART) -f environments/$(or $(ENV),staging)/values.yaml

up:             ## Create local kind cluster + ArgoCD
	./scripts/bootstrap-kind.sh

down:           ## Delete local kind cluster
	kind delete cluster --name gitops-starter
