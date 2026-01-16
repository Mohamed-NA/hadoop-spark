#!/bin/bash
# ============================================================
# Hadoop/Spark Teaching Lab - Complete Reset Script
# ============================================================
#
# WARNING: This permanently deletes all cluster data!
#
# Removes:
#   - All running containers
#   - All HDFS data and volumes
#   - Spark logs and temporary files
#   - Generated output data
#
# Usage: ./reset-lab.sh
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

cd "$PROJECT_DIR"

# Color codes
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m'

# Display warning
echo -e "${YELLOW}"
echo "╔════════════════════════════════════════════════════════════╗"
echo "║           WARNING: Complete Lab Reset                       ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo -e "${NC}\n"

echo "This will:"
echo "  - Stop all containers"
echo "  - Remove all HDFS data"
echo "  - Remove all Spark logs"
echo "  - Remove all volumes"
echo ""

# Confirmation prompt
read -p "Are you sure you want to reset? (y/N): " -n 1 -r
echo ""

if [[ ! $REPLY =~ ^[Yy]$ ]]; then
    echo -e "${YELLOW}Reset cancelled.${NC}"
    exit 0
fi

# Step 1: Stop containers
echo -e "${BLUE}[1/3] Stopping containers...${NC}"
if docker-compose down -v --remove-orphans 2>/dev/null; then
    echo -e "${GREEN}✓ Containers stopped${NC}"
else
    echo -e "${YELLOW}⚠ Some containers may have already been stopped${NC}"
fi

# Step 2: Remove orphan volumes
echo -e "${BLUE}[2/3] Removing orphan volumes...${NC}"
docker volume prune -f 2>/dev/null || echo -e "${YELLOW}⚠ No orphan volumes found${NC}"

# Step 3: Clean up data
echo -e "${BLUE}[3/3] Cleaning up local data...${NC}"
if [ -d "$PROJECT_DIR/data/output" ]; then
    rm -rf "$PROJECT_DIR/data/output"
    echo -e "${GREEN}✓ Output data removed${NC}"
fi

echo ""
echo -e "${GREEN}✓ Lab has been completely reset${NC}"
echo ""
echo "To start fresh, run: ./scripts/start-lab.sh"

