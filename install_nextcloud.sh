#!/bin/bash

# ==============================================================================
# Script Name: install_nextcloud.sh
# Purpose: Deploy NextCloud + MariaDB for Apex Legal Partners (Project Demo)
# Authors: Emma, Brandon, Wade
# Environment: Ubuntu Linux Virtual Machine
# ==============================================================================

# ===== ADDED =====
# Stop the script if a command fails.
set -e

# Ensure the script is running as root
if [ "$EUID" -ne 0 ]; then
  echo "❌ Error: Please run this script with sudo."
  exit 1
fi

echo "=================================================="
echo "🚀 Starting NextCloud Deployment for Apex Legal..."
echo "=================================================="

# 1. Update the system packages
echo "🔄 Updating system repositories..."
apt-get update -y && apt-get upgrade -y

# ===== ADDED =====
# Install curl if it is not already installed.
if ! command -v curl &> /dev/null; then
    echo "🔧 Installing curl..."
    apt-get install -y curl
fi

# 2. Install Docker if it's not already installed
if ! command -v docker &> /dev/null; then
    echo "🐳 Docker not found. Installing Docker..."
    curl -fsSL https://get.docker.com | sh
    systemctl enable --now docker
else
    echo "✅ Docker is already installed."
fi

# ===== ADDED =====
# Verify that Docker is running.
if ! systemctl is-active --quiet docker; then
    echo "❌ Error: Docker is not running."
    exit 1
fi

# 3. Create a dedicated network for our Nextcloud containers
echo "🌐 Creating internal Docker network..."

# ===== CHANGED =====
# Check whether the network exists before creating it.
if ! docker network inspect nextcloud_network &> /dev/null; then
    docker network create nextcloud_network
else
    echo "✅ Docker network already exists."
fi

# ===== ADDED =====
# Remove previous demo containers so the script can be run again.
if docker container inspect nextcloud-app &> /dev/null; then
    echo "🧹 Removing old Nextcloud container..."
    docker rm -f nextcloud-app
fi

if docker container inspect nextcloud-db &> /dev/null; then
    echo "🧹 Removing old MariaDB container..."
    docker rm -f nextcloud-db
fi

# 4. Deploy MariaDB Database Container
echo "🗄️ Launching MariaDB Database Container..."
docker run -d \
  --name nextcloud-db \
  --network nextcloud_network \
  -v nextcloud_db_data:/var/lib/mysql \
  -e MYSQL_ROOT_PASSWORD=ApexSecureRootPass2026 \
  -e MYSQL_PASSWORD=ApexDbPassword2026 \
  -e MYSQL_DATABASE=nextcloud \
  -e MYSQL_USER=nextcloud \
  --restart unless-stopped \
  mariadb:10.6 \
  --transaction-isolation=READ-COMMITTED \
  --binlog-format=ROW

# ===== ADDED =====
# Give MariaDB time to complete its initial startup.
echo "⏳ Waiting for the database to initialize..."
sleep 15

# 5. Deploy Nextcloud Container mapped to host port 8080
echo "☁️ Launching Nextcloud Web Application Container..."
docker run -d \
  --name nextcloud-app \
  --network nextcloud_network \
  -p 8080:80 \
  -v nextcloud_app_data:/var/www/html \
  -e MYSQL_HOST=nextcloud-db \
  -e MYSQL_PASSWORD=ApexDbPassword2026 \
  -e MYSQL_DATABASE=nextcloud \
  -e MYSQL_USER=nextcloud \
  --restart unless-stopped \
  nextcloud:latest

# ===== ADDED =====
# Verify and display the running containers.
echo
echo "📋 Checking container status..."
docker ps \
  --filter "name=nextcloud-db" \
  --filter "name=nextcloud-app" \
  --format "table {{.Names}}\t{{.Status}}\t{{.Ports}}"

echo "=================================================="
echo "🎉 SUCCESS: Nextcloud has been deployed!"
echo "👉 Open a browser inside the Linux VM and go to:"
echo "   http://localhost:8080"
echo "=================================================="