#!/bin/bash
set -e

echo "Checking if Docker is installed..."
if ! command -v docker &> /dev/null; then
    echo "Docker not found. Installing Docker..."
    curl -fsSL https://get.docker.com -o get-docker.sh
    sh get-docker.sh > /dev/null
    systemctl enable docker
    systemctl start docker
else
    echo "Docker already installed."
fi

echo "Deploying OpenWebUI..."
docker run -d -p 3000:8080 -e OPENAI_API_BASE_URL="https://openrouter.ai/api/v1" -e OPENAI_API_KEY="your_openrouter_key" -v open-webui:/app/backend/data --name open-webui --restart always ghcr.io/open-webui/open-webui:main || echo "OpenWebUI container may already exist"

echo "Deploying Postgres MCP Server..."
docker run -d -p 8000:8000 -e POSTGRES_USERNAME=readonly_user -e POSTGRES_PASSWORD=your_secure_password -e POSTGRES_HOST=192.168.2.40 -e POSTGRES_PORT=5432 -e POSTGRES_DATABASE=dummy_db -e POSTGRES_SSL_MODE=disable crystaldba/postgres-mcp --access-mode=restricted --transport=streamable-http --streamable-http-host=0.0.0.0 --streamable-http-port=8000 || echo "Postgres MCP container may already exist"

echo "Waiting for containers to initialize..."
sleep 5
docker ps

echo "Setup script for VM2 completed successfully."
