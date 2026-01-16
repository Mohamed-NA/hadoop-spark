#!/bin/bash
# ============================================================
# Spark Entrypoint Script
# ============================================================
#
# Configures Spark and starts appropriate services
# (History Server or Spark Client)
#
# Supported modes via SPARK_MODE env var:
#   history  - Spark History Server
#   client   - Spark Client (interactive)
#
# Configuration:
#   SPARK_CONF_* environment variables configure spark-defaults.conf
#   Double underscores (__) convert to dots (.) in property names
# ============================================================

set -euo pipefail

# Configuration
readonly SPARK_MODE="${SPARK_MODE:-client}"
readonly SPARK_HOME="${SPARK_HOME:-/opt/spark}"
readonly HADOOP_CONF_DIR="${HADOOP_CONF_DIR:-/etc/hadoop/conf}"
export YARN_CONF_DIR="$HADOOP_CONF_DIR"

# Service wait parameters
readonly NAMENODE_TIMEOUT=60
readonly RESOURCEMANAGER_TIMEOUT=60
readonly WAIT_INTERVAL=2

# Logging functions
log() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] $*"
}

log_error() {
    echo "[$(date +'%Y-%m-%d %H:%M:%S')] ERROR: $*" >&2
}

# ============================================================
# Configuration Management
# ============================================================

configure_spark() {
    log "Configuring Spark from environment variables..."
    local spark_defaults="$SPARK_HOME/conf/spark-defaults.conf"
    
    # Create or truncate file
    > "$spark_defaults"
    
    # Convert SPARK_CONF_ environment variables
    # Use double underscore (__) to represent dots in property names
    while IFS='=' read -r name value; do
        # Remove SPARK_CONF_ prefix and convert __ to .
        prop_name=$(echo "${name#SPARK_CONF_}" | sed 's/__/./g')
        echo "$prop_name $value" >> "$spark_defaults"
        log "  Added: $prop_name=$value"
    done < <(printenv | grep "^SPARK_CONF_" || true)
}

configure_hadoop_client() {
    log "Configuring Hadoop client for HDFS and YARN access..."
    mkdir -p "$HADOOP_CONF_DIR"
    
    # Create core-site.xml
    cat > "$HADOOP_CONF_DIR/core-site.xml" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<configuration>
    <property>
        <name>fs.defaultFS</name>
        <value>hdfs://namenode:9000</value>
    </property>
</configuration>
EOF
    
    # Create yarn-site.xml with full RM endpoints for Spark-on-YARN
    cat > "$HADOOP_CONF_DIR/yarn-site.xml" << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<configuration>
    <property>
        <name>yarn.resourcemanager.hostname</name>
        <value>resourcemanager</value>
    </property>
    <property>
        <name>yarn.resourcemanager.address</name>
        <value>resourcemanager:8032</value>
    </property>
    <property>
        <name>yarn.resourcemanager.scheduler.address</name>
        <value>resourcemanager:8030</value>
    </property>
    <property>
        <name>yarn.resourcemanager.webapp.address</name>
        <value>resourcemanager:8088</value>
    </property>
    <property>
        <name>yarn.resourcemanager.resource-tracker.address</name>
        <value>resourcemanager:8031</value>
    </property>
</configuration>
EOF
    
    log "Hadoop client configuration created"
}

# ============================================================
# Service Health Checks
# ============================================================

wait_for_hdfs() {
    log "Waiting for HDFS NameNode..."
    local elapsed=0
    local timeout=$((NAMENODE_TIMEOUT * 2))
    
    while [ $elapsed -lt $timeout ]; do
        if nc -z namenode 9000 2>/dev/null; then
            log "HDFS is ready!"
            return 0
        fi
        sleep $WAIT_INTERVAL
        elapsed=$((elapsed + WAIT_INTERVAL))
    done
    
    log_error "HDFS NameNode failed to respond"
    return 1
}

wait_for_yarn() {
    log "Waiting for YARN ResourceManager..."
    local elapsed=0
    local timeout=$((RESOURCEMANAGER_TIMEOUT * 2))
    
    while [ $elapsed -lt $timeout ]; do
        if nc -z resourcemanager 8032 2>/dev/null; then
            log "YARN ResourceManager is ready!"
            sleep 5  # Extra wait for ResourceManager to fully initialize
            return 0
        fi
        sleep $WAIT_INTERVAL
        elapsed=$((elapsed + WAIT_INTERVAL))
    done
    
    log_error "YARN ResourceManager failed to respond"
    return 1
}

# ============================================================
# Directory Initialization
# ============================================================

init_local_spark_logs() {
    log "Initializing local Spark log directories..."
    mkdir -p /spark-logs
    chmod 777 /spark-logs
    mkdir -p /tmp/spark-events
    chmod 777 /tmp/spark-events
    log "Local directories initialized"
}

init_hdfs_spark_logs() {
    log "Initializing /spark-logs in HDFS..."
    sleep 5  # Wait for HDFS to be fully ready for writes
    
    if $HADOOP_HOME/bin/hdfs dfs -test -d /spark-logs 2>/dev/null; then
        log "/spark-logs directory already exists in HDFS"
    else
        if $HADOOP_HOME/bin/hdfs dfs -mkdir -p /spark-logs 2>/dev/null; then
            $HADOOP_HOME/bin/hdfs dfs -chmod 1777 /spark-logs
            log "Created /spark-logs in HDFS with permissions 1777"
        else
            log_error "Failed to create /spark-logs in HDFS"
        fi
    fi
}

# ============================================================
# Service Startup
# ============================================================

start_history_server() {
    log "Starting Spark History Server (mode: history)..."
    
    if ! wait_for_hdfs; then
        log_error "Cannot start History Server without HDFS"
        return 1
    fi
    
    init_local_spark_logs
    init_hdfs_spark_logs
    mkdir -p "$SPARK_HOME/logs"
    
    log "Spark History Server starting on port 18080..."
    exec "$SPARK_HOME/bin/spark-class" \
        org.apache.spark.deploy.history.HistoryServer \
        --properties-file "$SPARK_HOME/conf/spark-defaults.conf"
}

start_client() {
    log "Starting Spark Client (mode: client)..."
    
    if ! wait_for_hdfs || ! wait_for_yarn; then
        log_error "Cannot start client without HDFS and YARN"
        return 1
    fi
    
    init_local_spark_logs
    log "Spark client ready for interactive use"
    
    # Keep container running
    exec tail -f /dev/null
}

# ============================================================
# Main Entry Point
# ============================================================

main() {
    log "Spark Entrypoint Script Started"
    
    # Configure services
    configure_spark
    configure_hadoop_client
    
    # Start appropriate service based on mode
    case "$SPARK_MODE" in
        history)
            start_history_server
            ;;
        client)
            start_client
            ;;
        *)
            log_error "Unknown Spark mode: $SPARK_MODE (expected: history or client)"
            exit 1
            ;;
    esac
}

main "$@"

