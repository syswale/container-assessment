#!/bin/bash
echo "Building Docker image..."
docker build -t muchtodo-backend:v1 .
echo "Build complete."
