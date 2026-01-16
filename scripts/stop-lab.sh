#!/bin/bash
# ============================================================
# Hadoop/Spark Teaching Lab - Stop Script
# ============================================================
#
# Stops the Docker cluster with optional data cleanup
#
# Usage: ./stop-lab.sh [OPTIONS]
#   -v, --volumes    Remove all data volumes (WARNING: deletes data)
#   -f, --force      Skip confirmation prompt
#   -h, --help       Show help message
#
# Exit code: 0 on success, 1 on error/cancellation
# ============================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(dirname "$SCRIPT_DIR")"

cd "$PROJECT_DIR"

# Configuration
REMOVE_VOLUMES=false
FORCE=false

# Color codes
readonly RED='\033[0;31m'
readonly GREEN='\033[0;32m'
readonly YELLOW='\033[1;33m'
readonly BLUE='\033[0;34m'
readonly NC='\033[0m'

# Helper functions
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

show_help() {
    cat << EOF
Usage: $(basename "$0") [OPTIONS]

Options:
  -v, --volumes    Remove all data volumes (WARNING: deletes all data)
  -f, --force      Skip confirmation prompt
  -h, --help       Show this help message

Examples:
  $(basename "$0")                    # Stop cluster, keep data
  $(basename "$0") --volumes          # Stop cluster, delete all data
  $(basename "$0") --volumes --force  # Delete data without prompting
EOF
}

# Parse arguments
while [[ $# -gt 0 ]]; do
    case "$1" in
        -v|--volumes)
            REMOVE_VOLUMES=true
            shift
            ;;
        -f|--force)
            FORCE=true
            shift
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            log_error "Unknown option: $1"
            show_help
            exit 1
            ;;
    esac
done

# Display header
echo -e "${BLUE}"
echo "╔════════════════════════════════════════════════════════════╗"
echo "║     Hadoop/Spark Teaching Lab - Stopping Cluster          ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo -e "${NC}\n"

# Confirmation prompt
if [ "$FORCE" = false ]; then
    if [ "$REMOVE_VOLUMES" = true ]; then
        log_warning "This will remove all data volumes!"
        echo "All data will be permanently deleted."
        read -p "Are you sure? (yes/no): " -r
        if [[ ! $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
            log_warning "Cancelled."
            exit 0
        fi
    else
        read -p "Stop the cluster? (yes/no): " -r
        if [[ ! $REPLY =~ ^[Yy][Ee][Ss]$ ]]; then
            log_warning "Cancelled."
            exit 0
        fi
    fi
fi

# Stop containers
echo -e "${BLUE}Stopping containers...${NC}"
if [ "$REMOVE_VOLUMES" = true ]; then
    if docker-compose down -v 2>/dev/null; then
        log_success "Cluster stopped and all volumes removed"
    else
        log_warning "Could not remove some volumes (may already be removed)"
    fi
else
    if docker-compose down 2>/dev/null; then
        log_success "Cluster stopped successfully"
    else
        log_warning "Cluster may have already been stopped"
    fi
fi

echo ""
if [ "$REMOVE_VOLUMES" = false ]; then
    echo "Note: Data volumes are preserved."
    echo "To remove all data and start fresh, run:"
    echo -e "  ${BLUE}./scripts/stop-lab.sh --volumes${NC}"
else
    echo -e "${GREEN}All data volumes have been removed.${NC}"
fi

