#!/bin/bash
set -e

echo "Creating Kind cluster..."
kind create cluster --name muchtodo

echo "Loading local Docker image into Kind..."
kind load docker-image muchtodo-backend:latest --name muchtodo

echo "Installing NGINX Ingress Controller..."
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml

echo "Waiting for ingress controller to be ready..."
kubectl wait --namespace ingress-nginx \
  --for=condition=ready pod \
  --selector=app.kubernetes.io/component=controller \
  --timeout=90s

echo "Deploying application..."
kubectl apply -f kubernetes/namespace.yaml
kubectl apply -f kubernetes/mongodb/
kubectl apply -f kubernetes/backend/
kubectl apply -f kubernetes/ingress.yaml

echo "── Waiting for pods to be ready..."
kubectl wait --namespace muchtodo \
  --for=condition=ready pod \
  --selector=app=backend \
  --timeout=120s

echo "── Deployment complete."
kubectl get all -n muchtodo