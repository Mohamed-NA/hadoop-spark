#!/bin/bash
# ============================================================
# Apache Airflow Entrypoint Script
# ============================================================
#
# Initializes and starts Airflow services
#
# Supported modes via AIRFLOW_MODE env var:
#   webserver  - Web UI server
#   scheduler  - DAG scheduler
#   worker     - Celery worker
#   init       - Initialize database and connections only
#
# Dependencies:
#   - PostgreSQL database (for metadata store)
#   - Hadoop/HDFS and YARN (for DAG execution)
#   - Hive and Spark (optional, for DAG tasks)
# ============================================================

set -euo pipefail

# Configuration
readonly AIRFLOW_MODE="${AIRFLOW_MODE:-webserver}"
readonly POSTGRES_HOST="${POSTGRES_HOST:-postgres}"
readonly POSTGRES_PORT="${POSTGRES_PORT:-5432}"
readonly INIT_WAIT_TIMEOUT=30
readonly SERVICE_WAIT_INTERVAL=2
readonly WEBSERVER_INIT_DELAY=15

# Admin credentials (should be overridden via environment)
readonly ADMIN_USERNAME="${AIRFLOW_ADMIN_USERNAME:-admin}"
readonly ADMIN_FIRSTNAME="${AIRFLOW_ADMIN_FIRSTNAME:-Admin}"
readonly ADMIN_LASTNAME="${AIRFLOW_ADMIN_LASTNAME:-User}"
readonly ADMIN_EMAIL="${AIRFLOW_ADMIN_EMAIL:-admin@example.com}"
readonly ADMIN_PASSWORD="${AIRFLOW_ADMIN_PASSWORD:-admin}"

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

wait_for_postgres() {
    log "Waiting for PostgreSQL to be ready..."
    local elapsed=0
    local timeout=$((INIT_WAIT_TIMEOUT * 3))
    
    while [ $elapsed -lt $timeout ]; do
        if nc -z "$POSTGRES_HOST" "$POSTGRES_PORT" 2>/dev/null; then
            log_success "PostgreSQL is ready!"
            return 0
        fi
        sleep $SERVICE_WAIT_INTERVAL
        elapsed=$((elapsed + SERVICE_WAIT_INTERVAL))
    done
    
    log_error "PostgreSQL did not respond within ${timeout}s"
    return 1
}

# ============================================================
# Database Initialization
# ============================================================

init_airflow_db() {
    log "Initializing Airflow database..."
    if airflow db migrate; then
        log_success "Airflow database initialized"
        return 0
    else
        log_error "Failed to initialize Airflow database"
        return 1
    fi
}

create_admin_user() {
    log "Creating admin user..."
    
    if airflow users create \
        --username "$ADMIN_USERNAME" \
        --firstname "$ADMIN_FIRSTNAME" \
        --lastname "$ADMIN_LASTNAME" \
        --role Admin \
        --email "$ADMIN_EMAIL" \
        --password "$ADMIN_PASSWORD" \
        2>/dev/null; then
        log_success "Admin user created"
    else
        log_success "Admin user already exists"
    fi
}

# ============================================================
# Connection Management
# ============================================================

create_connections() {
    log "Creating Airflow connections..."
    
    # HDFS connection
    if airflow connections add 'hdfs_default' \
        --conn-type 'hdfs' \
        --conn-host 'namenode' \
        --conn-port 9000 \
        2>/dev/null; then
        log "  ✓ HDFS connection created"
    else
        log_success "  HDFS connection already exists"
    fi
    
    # Hive connection
    if airflow connections add 'hive_default' \
        --conn-type 'hive_cli' \
        --conn-host 'hiveserver2' \
        --conn-port 10000 \
        --conn-schema 'default' \
        2>/dev/null; then
        log "  ✓ Hive connection created"
    else
        log_success "  Hive connection already exists"
    fi
    
    # Spark connection
    if airflow connections add 'spark_default' \
        --conn-type 'spark' \
        --conn-host 'spark-client' \
        --conn-extra '{"deploy-mode": "client", "spark-home": "/opt/spark", "queue": "default"}' \
        2>/dev/null; then
        log "  ✓ Spark connection created"
    else
        log_success "  Spark connection already exists"
    fi
    
    log_success "Connections configured"
}

# ============================================================
# Service Startup
# ============================================================

start_webserver() {
    log "Starting Airflow Webserver..."
    
    if ! wait_for_postgres; then
        log_error "Cannot start webserver without PostgreSQL"
        return 1
    fi
    
    init_airflow_db || return 1
    create_admin_user
    create_connections
    
    log "Airflow Webserver starting on port 8080..."
    exec airflow webserver
}

start_scheduler() {
    log "Starting Airflow Scheduler..."
    
    if ! wait_for_postgres; then
        log_error "Cannot start scheduler without PostgreSQL"
        return 1
    fi
    
    # Wait for webserver to initialize DB
    log "Waiting for webserver initialization..."
    sleep "$WEBSERVER_INIT_DELAY"
    
    log "Airflow Scheduler starting..."
    exec airflow scheduler
}

start_worker() {
    log "Starting Airflow Celery Worker..."
    
    if ! wait_for_postgres; then
        log_error "Cannot start worker without PostgreSQL"
        return 1
    fi
    
    # Wait for webserver to initialize DB
    log "Waiting for webserver initialization..."
    sleep "$WEBSERVER_INIT_DELAY"
    
    log "Airflow Celery Worker starting..."
    exec airflow celery worker
}

init_only() {
    log "Initializing Airflow (init mode)..."
    
    if ! wait_for_postgres; then
        log_error "Cannot initialize without PostgreSQL"
        return 1
    fi
    
    init_airflow_db || return 1
    create_admin_user
    create_connections
    
    log_success "Airflow initialization complete"
    return 0
}

# ============================================================
# Main Entry Point
# ============================================================

main() {
    log "Apache Airflow Entrypoint Script Started (mode: $AIRFLOW_MODE)"
    
    case "$AIRFLOW_MODE" in
        webserver)
            start_webserver
            ;;
        scheduler)
            start_scheduler
            ;;
        worker)
            start_worker
            ;;
        init)
            init_only
            ;;
        *)
            log_error "Unknown AIRFLOW_MODE: $AIRFLOW_MODE"
            log_error "Valid modes: webserver, scheduler, worker, init"
            exit 1
            ;;
    esac
}

main "$@"

