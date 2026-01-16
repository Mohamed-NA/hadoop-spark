#!/bin/bash
# ============================================================
# Hadoop Entrypoint Script
# ============================================================
#
# Initializes Hadoop configuration from environment variables
# and manages cluster startup
#
# Supported environment variable patterns:
#   CORE_CONF_*   -> core-site.xml
#   HDFS_CONF_*   -> hdfs-site.xml
#   YARN_CONF_*   -> yarn-site.xml
#   MAPRED_CONF_* -> mapred-site.xml
#
# Variable naming: underscores (_) convert to dots (.)
#                 triple underscores (___) convert to hyphens (-)
# ============================================================

set -euo pipefail

# Configuration
readonly HADOOP_CONF_DIR="${HADOOP_CONF_DIR:-/etc/hadoop/conf}"
readonly XML_TEMPLATE='<?xml version="1.0" encoding="UTF-8"?>
<?xml-stylesheet type="text/xsl" href="configuration.xsl"?>
<configuration>
</configuration>'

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

configure_hadoop() {
    local file="$1"
    local prefix="$2"
    
    log "Configuring $file from ${prefix}* variables..."
    
    # Convert environment variables to XML properties
    while IFS='=' read -r name value; do
        # Remove prefix and convert ___ to - and _ to .
        prop_name=$(echo "${name#${prefix}}" | sed 's/___/-/g' | sed 's/_/./g')
        
        # Add property to config file if not already present
        if ! grep -q "<name>$prop_name</name>" "$file"; then
            sed -i "/<\/configuration>/i\\
    <property>\\
        <name>$prop_name</name>\\
        <value>$value</value>\\
    </property>" "$file"
            log "  Added: $prop_name=$value"
        fi
    done < <(printenv | grep "^${prefix}" || true)
}

init_config() {
    log "Initializing Hadoop configuration files..."
    mkdir -p "$HADOOP_CONF_DIR"
    
    # Initialize configuration files with XML template
    for file in core-site.xml hdfs-site.xml yarn-site.xml mapred-site.xml; do
        local filepath="$HADOOP_CONF_DIR/$file"
        if [ ! -f "$filepath" ] || [ ! -s "$filepath" ]; then
            log "Creating $file..."
            echo "$XML_TEMPLATE" > "$filepath"
        fi
    done
    
    # Apply environment variable configurations
    configure_hadoop "$HADOOP_CONF_DIR/core-site.xml" "CORE_CONF_"
    configure_hadoop "$HADOOP_CONF_DIR/hdfs-site.xml" "HDFS_CONF_"
    configure_hadoop "$HADOOP_CONF_DIR/yarn-site.xml" "YARN_CONF_"
    configure_hadoop "$HADOOP_CONF_DIR/mapred-site.xml" "MAPRED_CONF_"
}

# ============================================================
# Service Health Checks
# ============================================================

wait_for_namenode() {
    log "Waiting for NameNode to be ready..."
    local max_attempts=30
    local attempt=0
    
    while [ $attempt -lt $max_attempts ]; do
        if nc -z namenode 9000 2>/dev/null; then
            log "NameNode is ready!"
            return 0
        fi
        attempt=$((attempt + 1))
        sleep 2
    done
    
    log_error "NameNode failed to respond within $(($max_attempts * 2)) seconds"
    return 1
}

# ============================================================
# Hadoop Service Management
# ============================================================

start_hadoop() {
    local node_type="$1"
    
    log "Starting Hadoop $node_type..."
    
    case "$node_type" in
        namenode)
            log "Formatting HDFS namenode..."
            "$HADOOP_HOME/bin/hdfs" namenode -format -force
            "$HADOOP_HOME/bin/hdfs" --daemon start namenode
            ;;
        datanode)
            wait_for_namenode || return 1
            "$HADOOP_HOME/bin/hdfs" --daemon start datanode
            ;;
        resourcemanager)
            "$HADOOP_HOME/bin/yarn" --daemon start resourcemanager
            ;;
        nodemanager)
            "$HADOOP_HOME/bin/yarn" --daemon start nodemanager
            ;;
        *)
            log_error "Unknown node type: $node_type"
            return 1
            ;;
    esac
    
    log "Hadoop $node_type started"
}

# ============================================================
# Main Entry Point
# ============================================================

main() {
    log "Hadoop Entrypoint Script Started"
    
    # Initialize configuration
    init_config
    
    # Determine node type from HADOOP_NODE_TYPE or hostname
    local node_type="${HADOOP_NODE_TYPE:-namenode}"
    if [ -z "$node_type" ] || [ "$node_type" = "hadoop" ]; then
        node_type=$(hostname -f | cut -d. -f1)
    fi
    
    # Start the appropriate service
    if ! start_hadoop "$node_type"; then
        log_error "Failed to start Hadoop service"
        exit 1
    fi
    
    log "Hadoop $node_type service is running"
    
    # Keep container running
    tail -f /dev/null
}

main "$@"
}

# Start services based on node type
start_services() {
    case "$HADOOP_NODE_TYPE" in
        namenode)
            echo "Starting NameNode..."
            if [ ! -d "/hadoop/dfs/name/current" ]; then
                echo "Formatting NameNode..."
                hdfs namenode -format -force -nonInteractive
            fi
            exec hdfs namenode
            ;;
        datanode)
            wait_for_namenode
            echo "Starting DataNode..."
            exec hdfs datanode
            ;;
        resourcemanager)
            wait_for_namenode
            echo "Starting ResourceManager..."
            exec yarn resourcemanager
            ;;
        nodemanager)
            echo "Waiting for ResourceManager..."
            while ! nc -z resourcemanager 8032; do
                sleep 2
            done
            echo "Starting NodeManager..."
            exec yarn nodemanager
            ;;
        *)
            echo "Unknown node type: $HADOOP_NODE_TYPE"
            exit 1
            ;;
    esac
}

# Main
init_config
start_services

