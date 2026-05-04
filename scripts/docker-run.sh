#!/bin/bash
echo "Starting Docker Compose environment..."
docker-compose up  --build -d
echo "Environment running. Check status with 'docker-compose ps'."
