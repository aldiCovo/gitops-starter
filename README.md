# gitops-starter

A production-minded GitOps reference setup: **GitHub Actions → GHCR → Helm → ArgoCD (app-of-apps)**, with separate staging and production environments and PR-based promotion.

```
push to main ──► CI: test, build image, push ghcr.io/...:sha-abc1234
                     │
                     └─► commit image tag to environments/staging/values.yaml
                                   │
                         ArgoCD auto-syncs staging
                                   │
   "Promote" workflow (manual) ──► PR: copy tag to environments/production/values.yaml
                                   │
                         merge ──► ArgoCD auto-syncs production
```

Git is the single source of truth: every deploy (and every rollback) is a commit.

## Repository layout

```
app/                     Sample Go HTTP service (/, /healthz, /readyz), distroless non-root image
charts/sample-app/       Helm chart: Deployment, Service, Ingress, HPA, PDB
environments/
  staging/values.yaml    Auto-updated by CI
  production/values.yaml Updated only via promotion PR
argocd/
  root-app.yaml          App-of-apps entry point (the only thing you apply by hand)
  projects/demo.yaml     Scoped AppProject (allowed repo + namespaces)
  apps/                  One ArgoCD Application per environment
.github/workflows/
  ci.yaml                Test → build → push → bump staging tag
  promote.yaml           Manual staging → production promotion PR
scripts/bootstrap-kind.sh  Local cluster + ingress-nginx + ArgoCD in one command
```

## Quick start (local)

Requirements: `docker`, `kind`, `kubectl`, `helm`

```bash
# 1. (Forking? replace 'aldiCovo' / 'aldicovo' with your GitHub user)

# 2. Spin up kind + ArgoCD, and hand over to GitOps
make up

# 3. Watch ArgoCD create staging & production
kubectl -n argocd get applications -w
```

## Design decisions

| Decision | Why |
|---|---|
| App-of-apps root Application | One `kubectl apply` bootstraps everything; adding an app = adding a file |
| Scoped `AppProject` | Apps can only deploy from this repo into their own namespaces |
| Immutable `sha-xxxxxxx` image tags | Every running version maps to an exact commit; no `latest` drift |
| CI commits the tag, ArgoCD pulls | Cluster credentials never live in CI |
| Production via PR | Review + audit trail; rollback = `git revert` |
| Distroless, non-root, read-only rootfs | Small attack surface, passes Pod Security "restricted" |
| `maxUnavailable: 0` + readiness probe + PDB | Zero-downtime rollouts and node drains |

## Running on MicroK8s

```bash
microk8s enable ingress dns
```
Then set `ingress.className: public` in the environment values files.

## Rollback

```bash
git revert <commit that bumped the tag>
git push
```
ArgoCD syncs the previous version within its polling interval (or immediately with a webhook).

## License

MIT
