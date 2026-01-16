#!/bin/bash
# ============================================================
# Apache Hive Entrypoint Script
# ============================================================
#
# Initializes Hive metastore and starts appropriate services
#
# Supported modes via HIVE_MODE env var:
#   metastore    - Hive Metastore service
#   hiveserver2  - HiveServer2 SQL interface
#
# Dependencies:
#   - Hadoop HDFS (for warehouse directory)
#   - PostgreSQL (for metastore database)
# ============================================================

set -euo pipefail

# Configuration
readonly HIVE_MODE="${HIVE_MODE:-hiveserver2}"
readonly NAMENODE_HOST="${NAMENODE_HOST:-namenode}"
readonly NAMENODE_PORT="${NAMENODE_PORT:-9000}"
readonly POSTGRES_HOST="${POSTGRES_HOST:-postgres}"
readonly POSTGRES_PORT="${POSTGRES_PORT:-5432}"
readonly POSTGRES_USER="${POSTGRES_USER:-hive}"
readonly METASTORE_HOST="${METASTORE_HOST:-hive-metastore}"
readonly METASTORE_PORT="${METASTORE_PORT:-9083}"
readonly SERVICE_WAIT_TIMEOUT=60
readonly WAIT_INTERVAL=2

# Logging functions
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"
}

log_error() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: $*" >&2
}

log_success() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] ✓ $*"
}

# ============================================================
# Service Health Checks
# ============================================================

wait_for_hdfs() {
    log "Waiting for HDFS NameNode..."
    local elapsed=0
    local timeout=$((SERVICE_WAIT_TIMEOUT * 2))
    
    while [ $elapsed -lt $timeout ]; do
        if hdfs dfs -ls / > /dev/null 2>&1; then
            log_success "HDFS is ready"
            return 0
        fi
        sleep $WAIT_INTERVAL
        elapsed=$((elapsed + WAIT_INTERVAL))
    done
    
    log_error "HDFS did not respond within ${timeout}s"
    return 1
}

wait_for_postgres() {
    log "Waiting for PostgreSQL..."
    local elapsed=0
    local timeout=$((SERVICE_WAIT_TIMEOUT * 2))
    
    while [ $elapsed -lt $timeout ]; do
        if pg_isready -h "$POSTGRES_HOST" -p "$POSTGRES_PORT" -U "$POSTGRES_USER" > /dev/null 2>&1; then
            log_success "PostgreSQL is ready"
            return 0
        fi
        sleep $WAIT_INTERVAL
        elapsed=$((elapsed + WAIT_INTERVAL))
    done
    
    log_error "PostgreSQL did not respond within ${timeout}s"
    return 1
}

wait_for_metastore() {
    log "Waiting for Hive Metastore..."
    local elapsed=0
    local timeout=$((SERVICE_WAIT_TIMEOUT * 2))
    
    while [ $elapsed -lt $timeout ]; do
        if nc -z "$METASTORE_HOST" "$METASTORE_PORT" 2>/dev/null; then
            log_success "Hive Metastore is ready"
            return 0
        fi
        sleep $WAIT_INTERVAL
        elapsed=$((elapsed + WAIT_INTERVAL))
    done
    
    log_error "Hive Metastore did not respond within ${timeout}s"
    return 1
}

# ============================================================
# HDFS Directory Initialization
# ============================================================

init_hdfs_dirs() {
    log "Creating Hive directories in HDFS..."
    
    # Create warehouse directory
    if ! hdfs dfs -test -d /user/hive/warehouse 2>/dev/null; then
        hdfs dfs -mkdir -p /user/hive/warehouse
        log "  Created /user/hive/warehouse"
    fi
    
    # Create temporary directory
    if ! hdfs dfs -test -d /tmp/hive 2>/dev/null; then
        hdfs dfs -mkdir -p /tmp/hive
        log "  Created /tmp/hive"
    fi
    
    # Set permissions
    hdfs dfs -chmod 1777 /tmp/hive
    hdfs dfs -chmod 1777 /user/hive/warehouse
    
    log_success "HDFS directories initialized"
}

# ============================================================
# Metastore Initialization
# ============================================================

init_metastore_schema() {
    log "Checking Hive metastore schema..."
    
    if schematool -dbType postgres -info > /dev/null 2>&1; then
        log_success "Metastore schema already initialized"
        return 0
    fi
    
    log "Initializing Hive metastore schema..."
    if schematool -dbType postgres -initSchema; then
        log_success "Metastore schema initialized"
        return 0
    else
        log_error "Failed to initialize metastore schema"
        return 1
    fi
}

# ============================================================
# Service Startup
# ============================================================

start_metastore() {
    log "Starting Hive Metastore..."
    
    if ! wait_for_hdfs || ! wait_for_postgres; then
        log_error "Cannot start Metastore without dependencies"
        return 1
    fi
    
    init_hdfs_dirs || return 1
    init_metastore_schema || return 1
    
    log "Hive Metastore starting on port 9083..."
    exec hive --service metastore
}

start_hiveserver2() {
    log "Starting HiveServer2..."
    
    if ! wait_for_metastore; then
        log_error "Cannot start HiveServer2 without Metastore"
        return 1
    fi
    
    log "HiveServer2 starting on port 10000..."
    exec hive --service hiveserver2
}

# ============================================================
# Main Entry Point
# ============================================================

main() {
    log "Apache Hive Entrypoint Script Started (mode: $HIVE_MODE)"
    
    case "$HIVE_MODE" in
        metastore)
            start_metastore
            ;;
        hiveserver2)
            start_hiveserver2
            ;;
        *)
            log_error "Unknown HIVE_MODE: $HIVE_MODE"
            log_error "Valid modes: metastore, hiveserver2"
            exit 1
            ;;
    esac
}

main "$@"
        exec hive --service hiveserver2
        ;;
    cli)
        echo "Starting Hive CLI..."
        exec /bin/bash
        ;;
    *)
        echo "Unknown HIVE_MODE: ${HIVE_MODE}"
        echo "Valid modes: metastore, hiveserver2, cli"
        exit 1
        ;;
esac

