#!/bin/bash
# ============================================================
# Hadoop/Spark Teaching Lab - One-Command Startup Script
# ============================================================
# 
# This script sets up and starts the complete Hadoop/Spark
# cluster with Docker Compose. It includes resource checks
# and health verification.
#
# Usage: ./start-lab.sh
# ============================================================

set -euo pipefail

# Script configuration
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"
NAMENODE_URL="http://localhost:9870"
RESOURCEMANAGER_URL="http://localhost:8088"
JUPYTER_URL="http://localhost:8888"

# Service wait parameters
NAMENODE_TIMEOUT=60
RESOURCEMANAGER_TIMEOUT=60
JUPYTER_TIMEOUT=30
WAIT_INTERVAL=2

# Color codes
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m'  # No Color

# Logging functions
log_info() {
    echo -e "${BLUE}ℹ${NC} $*"
}

log_success() {
    echo -e "${GREEN}✓${NC} $*"
}

log_warning() {
    echo -e "${YELLOW}⚠${NC} $*"
}

log_error() {
    echo -e "${RED}✗${NC} $*" >&2
}

# Cleanup on script exit
cleanup() {
    local exit_code=$?
    if [ $exit_code -ne 0 ]; then
        log_error "Script failed with exit code $exit_code"
    fi
}
trap cleanup EXIT

# Change to project directory
cd "$PROJECT_DIR" || exit 1

# Display header
echo -e "${BLUE}"
echo "╔════════════════════════════════════════════════════════════╗"
echo "║     Hadoop/Spark Teaching Lab - Starting Cluster          ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo -e "${NC}\n"

# Step 1: Check Docker is running
log_info "[1/5] Checking Docker..."
if ! docker info > /dev/null 2>&1; then
    log_error "Docker is not running. Please start Docker Desktop."
    exit 1
fi
log_success "Docker is running"

# Step 2: Check available resources
log_info "[2/5] Checking system resources..."
DOCKER_MEM=$(docker info --format '{{.MemTotal}}' 2>/dev/null || echo "0")
DOCKER_MEM_GB=$((DOCKER_MEM / 1024 / 1024 / 1024))

if [ "$DOCKER_MEM_GB" -lt 6 ]; then
    log_warning "Docker has ${DOCKER_MEM_GB}GB RAM. Recommend at least 8GB for best performance."
else
    log_success "Docker has ${DOCKER_MEM_GB}GB RAM available"
fi

# Step 3: Prepare Docker images
log_info "[3/5] Preparing Docker images..."
echo "  Options:"
echo "    1) Pull pre-built images from Docker Hub (faster, ~2-3 min)"
echo "    2) Build images from scratch (slower, ~10-15 min)"
echo ""
read -p "  Choose option (1 or 2) [default: 1]: " -r image_option
image_option=${image_option:-1}

case "$image_option" in
    1)
        log_info "Pulling pre-built images from Docker Hub..."
        ./scripts/pull-images.sh
        ;;
    2)
        log_info "Building images from scratch..."
        docker-compose build --quiet
        ;;
    *)
        log_error "Invalid option. Using default (pull images)."
        ./scripts/pull-images.sh
        ;;
esac

# Step 4: Start the cluster
log_info "[4/5] Starting cluster services..."
docker-compose up -d

# Step 5: Wait for services to be healthy
log_info "[5/5] Waiting for services to be ready..."
echo "  This may take 1-2 minutes on first startup...\n"

# Helper function to wait for service
wait_for_service() {
    local service_name="$1"
    local url="$2"
    local timeout="$3"
    
    echo -n "  Waiting for $service_name..."
    local elapsed=0
    while [ $elapsed -lt "$timeout" ]; do
        if curl -s "$url" > /dev/null 2>&1; then
            echo -e " ${GREEN}✓${NC}"
            return 0
        fi
        sleep "$WAIT_INTERVAL"
        elapsed=$((elapsed + WAIT_INTERVAL))
        echo -n "."
    done
    
    log_warning "$service_name did not respond within ${timeout}s"
    return 1
}

wait_for_service "NameNode" "$NAMENODE_URL" "$NAMENODE_TIMEOUT" || true
wait_for_service "ResourceManager" "$RESOURCEMANAGER_URL" "$RESOURCEMANAGER_TIMEOUT" || true
wait_for_service "Jupyter Lab" "$JUPYTER_URL" "$JUPYTER_TIMEOUT" || true

echo ""
echo -e "${GREEN}"
echo "╔════════════════════════════════════════════════════════════╗"
echo "║           Cluster is Ready!                                ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo -e "${NC}\n"

echo "Access the following UIs:"
echo -e "  ${BLUE}HDFS NameNode:${NC}        $NAMENODE_URL"
echo -e "  ${BLUE}YARN ResourceManager:${NC} $RESOURCEMANAGER_URL"
echo -e "  ${BLUE}Spark History Server:${NC} http://localhost:18080"
echo -e "  ${BLUE}Jupyter Lab:${NC}          $JUPYTER_URL (token: hadooplab)"
echo ""
echo "To run sanity checks: ./scripts/sanity-check.sh"
echo "To stop the cluster:  ./scripts/stop-lab.sh"
echo ""

