# MuchToDo: Containerised Go API on Docker Compose and Kubernetes (Kind)

The MuchToDo Go REST API (Gin, MongoDB, JWT), taken from source code to a running app in two steps: first **Docker Compose**, then a **local Kubernetes cluster (Kind)** with an NGINX Ingress.

## Architecture (Kubernetes)

```mermaid
flowchart LR
    user([Browser / curl]) -->|"localhost:8080"| kindport["Kind node<br/>hostPort 8080 → 80"]

    subgraph kind["Kind cluster: muchtodo"]
        ingress["ingress-nginx<br/>controller"]
        subgraph ns["namespace: muchtodo"]
            ing{{"Ingress<br/>muchtodo-ingress<br/>path /"}}
            svc["Service<br/>muchtodo-backend :8080"]
            be["Deployment: backend<br/>Go API, non-root"]
            dbsvc["Service<br/>muchtodo-db :27017"]
            mongo["Deployment: mongodb"]
            pvc[("PVC mongodb-pvc<br/>1Gi")]
            cm[/"ConfigMaps"/]
            sec[/"Secrets"/]
        end
    end

    kindport --> ingress --> ing --> svc --> be
    be -->|"MONGO_URI"| dbsvc --> mongo --> pvc
    cm -.-> be
    sec -.-> be
    cm -.-> mongo
    sec -.-> mongo
```

**Config and secrets are kept out of the image.** Non-secret settings (`PORT`, `DB_NAME`) come from a ConfigMap. Credentials (`MONGO_URI`, `JWT_SECRET_KEY`) come from a Secret. Both are injected with `envFrom`, so the same image runs in any environment.

## The image

A multi-stage `Dockerfile`:

| Stage | What happens |
|---|---|
| `golang:1.25-alpine` (builder) | `go mod download` first (cached layer), then a static build (`CGO_ENABLED=0`) of `./cmd/api` |
| `alpine` (runtime) | copies **only the binary**, creates `appuser`, runs as non-root, exposes 8080 |
| `HEALTHCHECK` | `curl -f http://localhost:8080/health` every 30 s |

## Run it

### Option A: Docker Compose

```bash
./scripts/docker-build.sh     # build the image
./scripts/docker-run.sh       # MongoDB and the API
curl http://localhost:8080/health
```

### Option B: Kubernetes on Kind

```bash
./scripts/k8s-deploy.sh
```

The script:
1. creates the Kind cluster `muchtodo` (`kind-config.yaml` maps host port 8080 to the node's port 80),
2. loads the locally built image into the cluster (no registry needed),
3. installs the ingress-nginx controller and waits for it to be ready,
4. applies the namespace, the MongoDB manifests (Deployment, Service, PVC, ConfigMap, Secret), the backend manifests, and the Ingress,
5. waits for the backend pod to be `Ready`.

```bash
curl http://localhost:8080/health    # {"cache":"disabled","database":"ok"}
kubectl get all -n muchtodo
./scripts/k8s-cleanup.sh             # delete everything
```

> The values in `kubernetes/*/…-secret.yaml` and `docker-compose.yaml` are **local demo values for a throwaway Kind cluster**. In a real environment, create Secrets from a secret manager or with `kubectl create secret` and keep them out of Git.

## Evidence

| | |
|---|---|
| **Multi-stage Docker build** ![build](evidence/docker-build-process.png) | **Compose stack running** ![compose](evidence/docker-compose-successful.png) |
| **Kind cluster created** ![kind](evidence/kind-cluster-creation.png) | **Manifests applied** ![deploy](evidence/deployment.png) |
| **`kubectl` status** ![kubectl](evidence/kubectl-status.png) | **`/health` on localhost:8080: database ok** ![health](evidence/health-endpoint-ok.png) |

## Repository layout

```text
cmd/api/main.go          entry point
internal/                auth, cache, config, database, handlers, middleware, models, routes
docs/                    generated Swagger spec
Dockerfile               multi-stage, non-root, healthcheck
docker-compose.yaml      MongoDB and the API
kind-config.yaml         single-node cluster, port 8080 → 80
kubernetes/              namespace, ingress, backend/, mongodb/
scripts/                 docker-build, docker-run, k8s-deploy, k8s-cleanup
```

## What I'd improve next

- Add **readiness and liveness probes** on `/health`, plus resource requests and limits, to the Deployments.
- Run MongoDB as a **StatefulSet** instead of a Deployment.
- Tag images by version instead of `latest`, and keep the image tag in `k8s-deploy.sh` in step with `backend-deployment.yaml`.
- Add a CI workflow (build, test, Trivy scan) like the one in [API-db](https://github.com/syswale/API-db).
