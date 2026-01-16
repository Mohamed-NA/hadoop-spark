#!/bin/bash
# ============================================================
# Hadoop/Spark Teaching Lab - Sanity Check Script
# ============================================================
#
# Verifies that all cluster services are running and healthy
#
# Usage: ./sanity-check.sh
# Exit code: 0 if all checks pass, 1 if any fail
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

# Counters
PASSED=0
FAILED=0

# Helper function for checks
check_condition() {
    local name="$1"
    local cmd="$2"
    
    echo -n "  $name... "
    if eval "$cmd" > /dev/null 2>&1; then
        echo -e "${GREEN}✓ PASS${NC}"
        ((PASSED++))
        return 0
    else
        echo -e "${RED}✗ FAIL${NC}"
        ((FAILED++))
        return 1
    fi
}

# Display header
echo -e "${BLUE}"
echo "╔════════════════════════════════════════════════════════════╗"
echo "║           Hadoop/Spark Lab - Sanity Checks                 ║"
echo "╚════════════════════════════════════════════════════════════╝"
echo -e "${NC}\n"

# Container Status Checks
echo -e "${YELLOW}[Container Status]${NC}"
check_condition "NameNode container" "docker ps | grep -q namenode"
check_condition "DataNode1 container" "docker ps | grep -q datanode1"
check_condition "DataNode2 container" "docker ps | grep -q datanode2"
check_condition "DataNode3 container" "docker ps | grep -q datanode3"
check_condition "ResourceManager container" "docker ps | grep -q resourcemanager"
check_condition "NodeManager1 container" "docker ps | grep -q nodemanager1"
check_condition "NodeManager2 container" "docker ps | grep -q nodemanager2"
check_condition "Jupyter container" "docker ps | grep -q jupyter"

# Web UI Checks
echo ""
echo -e "${YELLOW}[Web UIs]${NC}"
check_condition "HDFS NameNode UI (9870)" "curl -s http://localhost:9870 | grep -q 'NameNode'"
check_condition "YARN ResourceManager UI (8088)" "curl -s http://localhost:8088 | grep -q 'ResourceManager'"
check_condition "Spark History Server UI (18080)" "curl -s http://localhost:18080 | grep -qi 'spark'"
check_condition "Jupyter Lab UI (8888)" "curl -s http://localhost:8888 | grep -qi 'jupyter'"

# HDFS Cluster Health Checks
echo ""
echo -e "${YELLOW}[HDFS Cluster Health]${NC}"
check_condition "HDFS Safe Mode off" \
    "docker exec namenode hdfs dfsadmin -safemode get 2>/dev/null | grep -q 'OFF'"
check_condition "All DataNodes live" \
    "docker exec namenode hdfs dfsadmin -report 2>/dev/null | grep -q 'Live datanodes (3)'"
check_condition "HDFS file operations" \
    "docker exec namenode bash -c 'echo test | hdfs dfs -put - /test_sanity.txt && hdfs dfs -rm /test_sanity.txt' 2>/dev/null"

# YARN Cluster Health Checks
echo ""
echo -e "${YELLOW}[YARN Cluster Health]${NC}"
check_condition "YARN nodes active" \
    "docker exec resourcemanager yarn node -list 2>/dev/null | grep -q 'RUNNING'"

# Spark Connectivity Checks
echo ""
echo -e "${YELLOW}[Spark Connectivity]${NC}"
check_condition "Spark client ready" \
    "docker exec spark-client spark-submit --version 2>/dev/null"

# Summary
echo ""
echo "═══════════════════════════════════════════════════════════════"
echo -e "Results: ${GREEN}$PASSED passed${NC}, ${RED}$FAILED failed${NC}"
echo "═══════════════════════════════════════════════════════════════"

# Exit with appropriate code
if [ $FAILED -gt 0 ]; then
    echo ""
    echo -e "${YELLOW}Some checks failed. Try:${NC}"
    echo "  1. Wait a few more seconds for services to start"
    echo "  2. Run: docker-compose logs [service-name]"
    echo "  3. Check troubleshooting guide in docs/TROUBLESHOOTING.md"
    exit 1
fi

echo ""
echo -e "${GREEN}All checks passed! The lab is ready for use.${NC}"
exit 0

