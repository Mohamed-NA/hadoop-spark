#!/bin/bash
# ============================================================
# Jupyter Lab Startup Script
# ============================================================
#
# Initializes and starts Jupyter Lab with PySpark
#
# Configuration:
#   JUPYTER_TOKEN - Authentication token (default: hadooplab)
#   JAVA_HOME     - Java 11 required for Kryo serialization
#
# Dependencies:
#   - Hadoop HDFS NameNode
#   - YARN ResourceManager
# ============================================================

set -euo pipefail

# Configuration
readonly NAMENODE_HOST="${NAMENODE_HOST:-namenode}"
readonly NAMENODE_PORT="${NAMENODE_PORT:-9000}"
readonly RESOURCEMANAGER_HOST="${RESOURCEMANAGER_HOST:-resourcemanager}"
readonly RESOURCEMANAGER_PORT="${RESOURCEMANAGER_PORT:-8032}"
readonly JUPYTER_PORT="${JUPYTER_PORT:-8888}"
readonly JUPYTER_TOKEN="${JUPYTER_TOKEN:-hadooplab}"
readonly SERVICE_WAIT_TIMEOUT=60
readonly WAIT_INTERVAL=2

# Java configuration (Java 11 required for Kryo serialization)
export JAVA_HOME="${JAVA_HOME:-/usr/lib/jvm/java-11-openjdk-amd64}"
export PATH="$JAVA_HOME/bin:$PATH"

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
        if nc -z "$NAMENODE_HOST" "$NAMENODE_PORT" 2>/dev/null; then
            log_success "HDFS NameNode is ready"
            return 0
        fi
        sleep $WAIT_INTERVAL
        elapsed=$((elapsed + WAIT_INTERVAL))
    done
    
    log_error "HDFS NameNode did not respond within ${timeout}s"
    return 1
}

wait_for_yarn() {
    log "Waiting for YARN ResourceManager..."
    local elapsed=0
    local timeout=$((SERVICE_WAIT_TIMEOUT * 2))
    
    while [ $elapsed -lt $timeout ]; do
        if nc -z "$RESOURCEMANAGER_HOST" "$RESOURCEMANAGER_PORT" 2>/dev/null; then
            log_success "YARN ResourceManager is ready"
            # Extra wait for ResourceManager to fully initialize
            sleep 5
            return 0
        fi
        sleep $WAIT_INTERVAL
        elapsed=$((elapsed + WAIT_INTERVAL))
    done
    
    log_error "YARN ResourceManager did not respond within ${timeout}s"
    return 1
}

# ============================================================
# Environment Verification
# ============================================================

verify_java() {
    log "Verifying Java configuration..."
    
    if [ ! -x "$JAVA_HOME/bin/java" ]; then
        log_error "Java executable not found at $JAVA_HOME/bin/java"
        return 1
    fi
    
    local java_version
    java_version=$("$JAVA_HOME/bin/java" -version 2>&1 | head -n 1)
    log "  Java: $java_version"
    
    log_success "Java configuration verified"
    return 0
}

# ============================================================
# Main Entry Point
# ============================================================

main() {
    log "Jupyter Lab Startup Script Started"
    
    # Verify environment
    if ! verify_java; then
        log_error "Java verification failed"
        return 1
    fi
    
    # Wait for cluster services
    if ! wait_for_hdfs || ! wait_for_yarn; then
        log_error "Cannot start Jupyter without HDFS and YARN"
        return 1
    fi
    
    # Display startup information
    log "Starting Jupyter Lab..."
    log "  Port: $JUPYTER_PORT"
    log "  Token: $JUPYTER_TOKEN"
    log "  URL: http://localhost:$JUPYTER_PORT/?token=$JUPYTER_TOKEN"
    
    # Start Jupyter Lab
    exec jupyter lab \
        --ip=0.0.0.0 \
        --port="$JUPYTER_PORT" \
        --no-browser \
        --NotebookApp.token="$JUPYTER_TOKEN"
}

main "$@"

