#!/usr/bin/env bash
# Spin up a local kind cluster with ingress-nginx + ArgoCD, then hand control to GitOps.
# Requirements: docker, kind, kubectl
set -euo pipefail

CLUSTER=${CLUSTER:-gitops-starter}
ARGOCD_VERSION=${ARGOCD_VERSION:-stable}

echo ">> Creating kind cluster '${CLUSTER}'"
cat <<EOF | kind create cluster --name "${CLUSTER}" --config=-
kind: Cluster
apiVersion: kind.x-k8s.io/v1alpha4
nodes:
  - role: control-plane
    kubeadmConfigPatches:
      - |
        kind: InitConfiguration
        nodeRegistration:
          kubeletExtraArgs:
            node-labels: "ingress-ready=true"
    extraPortMappings:
      - { containerPort: 80,  hostPort: 80 }
      - { containerPort: 443, hostPort: 443 }
EOF

echo ">> Installing ingress-nginx"
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
kubectl wait -n ingress-nginx --for=condition=ready pod -l app.kubernetes.io/component=controller --timeout=180s

echo ">> Installing ArgoCD (${ARGOCD_VERSION})"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd -f "https://raw.githubusercontent.com/argoproj/argo-cd/${ARGOCD_VERSION}/manifests/install.yaml"
kubectl wait -n argocd --for=condition=available deploy --all --timeout=300s

echo ">> Applying root app (app-of-apps)"
kubectl apply -n argocd -f "$(dirname "$0")/../argocd/root-app.yaml"

PASS=$(kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d)
cat <<EOF

Done.
  ArgoCD UI : kubectl -n argocd port-forward svc/argocd-server 8443:443  ->  https://localhost:8443
  Login     : admin / ${PASS}
  Staging   : add "127.0.0.1 sample-app.staging.local" to /etc/hosts, then curl http://sample-app.staging.local
EOF
