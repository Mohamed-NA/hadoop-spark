# Hadoop/Spark Teaching Lab

A Docker-based environment for learning Hadoop HDFS and Apache Spark. This lab runs entirely on a single PC, simulating a realistic distributed cluster for hands-on learning.

## Quick Start

### Prerequisites

- Docker Desktop installed and running
- 8GB RAM minimum (16GB recommended)
- 20GB free disk space

### Option 1: Use Pre-built Images (Recommended - Fastest)

```bash
./scripts/pull-images.sh
./scripts/start-lab.sh
```

This pulls pre-built images from Docker Hub (takes 5-10 minutes depending on internet speed).

### Option 2: Build Images Locally

If you prefer to build images from scratch:

```bash
./scripts/pull-images.sh --build
./scripts/start-lab.sh
```

This builds all images locally (takes 20-30 minutes depending on your PC).

## Web UIs

| Service              | URL                                       | Purpose                                   |
| -------------------- | ----------------------------------------- | ----------------------------------------- |
| HDFS NameNode        | [localhost:9870](http://localhost:9870)   | Browse filesystem, DataNode health        |
| YARN ResourceManager | [localhost:8088](http://localhost:8088)   | Running applications, node status         |
| Spark History Server | [localhost:18080](http://localhost:18080) | Completed Spark job analysis              |
| HiveServer2 Web UI   | [localhost:10002](http://localhost:10002) | Hive query execution and monitoring       |
| Airflow Web UI       | [localhost:8080](http://localhost:8080)   | Workflow orchestration and DAG management |
| Jupyter Lab          | [localhost:8888](http://localhost:8888)   | Interactive notebooks with PySpark        |
| Spark App UI         | [localhost:4040](http://localhost:4040)   | Live Spark job details (when running)     |

**Jupyter Token:** `hadooplab`
**Airflow Credentials:** `airflow` / `airflow`

## Cluster Architecture

```yaml
┌────────────────────────────────────────────────────────────────┐
│                    Docker Network (hadoopnet)                  │
│                                                                │
│   ┌──────────────┐  ┌──────────────┐  ┌──────────────┐         │
│   │  DataNode 1  │  │  DataNode 2  │  │  DataNode 3  │         │
│   └──────────────┘  └──────────────┘  └──────────────┘         │
│         │                 │                  │                 │
│         └─────────────────┼──────────────────┘                 │
│                           ▼                                    │
│                    ┌────────────┐                              │
│                    │  NameNode  │ ← HDFS UI :9870              │
│                    └────────────┘                              │
│                                                                │
│              ┌──────────────┐  ┌──────────────┐                │
│              │NodeManager 1 │  │NodeManager 2 │                │
│              └──────────────┘  └──────────────┘                │
│                      │                 │                       │
│                      └─────────────────┘                       │
│                               ▼                                │
│                      ┌──────────────────┐                      │
│                      │ResourceManager   │ ← YARN UI :8088      │
│                      └──────────────────┘                      │
│                                                                │
│     ┌──────────────┐  ┌──────────────┐  ┌──────────────┐       │
│     │Spark History │  │  Jupyter Lab │  │ HiveServer2  │       │
│     │   Server     │  │  with PySpark│  │  (Hive SQL)  │       │
│     │ :18080       │  │    :8888     │  │   :10002     │       │
│     └──────────────┘  └──────────────┘  └──────────────┘       │
│                                                                │
│      ┌──────────────────────────────────────────────────┐      │
│      │         Hive Metastore (Thrift :9083)            │      │
│      │         PostgreSQL Database (:5432)              │      │
│      └──────────────────────────────────────────────────┘      │
│                                                                │
│      ┌──────────────────────────────────────────────────┐      │
│      │  Airflow Webserver :8080 & Scheduler             │      │
│      │  (Workflow Orchestration & DAG Management)       │      │
│      └──────────────────────────────────────────────────┘      │
└────────────────────────────────────────────────────────────────┘
```

## Directory Structure

```yaml
hadoop-spark-lab/
├── docker-compose.yml      # Cluster definition
├── docker/                 # Dockerfiles and configs
│   ├── hadoop/             # Hadoop HDFS/YARN
│   ├── spark/              # Spark & History Server
│   ├── jupyter/            # Jupyter Lab with PySpark
│   ├── hive/               # Hive Metastore & HiveServer2
│   ├── airflow/            # Airflow Webserver & Scheduler
│   └── postgres/           # PostgreSQL initialization
├── notebooks/              # Completed example notebooks
├── exercises/              # TODO versions for students
│   └── solutions/          # Answer keys
├── data/                   # Sample datasets
├── scripts/                # Startup and utility scripts
│   ├── start-lab.sh        # Start the cluster
│   ├── stop-lab.sh         # Stop the cluster
│   ├── build-images.sh     # Build Docker images
│   ├── tag-images.sh       # Tag for Docker Hub
│   └── push-images.sh      # Push to Docker Hub
└── docs/                   # Instructor and student guides
```

## Docker Hub Images

Pre-built images are available on Docker Hub for quick setup:

- `mohamedeshmawy/hadoop-spark-lab-hadoop:latest` - Hadoop HDFS/YARN
- `mohamedeshmawy/hadoop-spark-lab-spark:latest` - Spark & History Server
- `mohamedeshmawy/hadoop-spark-lab-hive:latest` - Apache Hive
- `mohamedeshmawy/hadoop-spark-lab-jupyter:latest` - Jupyter Lab with PySpark
- `mohamedeshmawy/hadoop-spark-lab-airflow:latest` - Apache Airflow

**Pull images:**

```bash
./scripts/pull-images.sh
```

**Or build locally:**

```bash
./scripts/pull-images.sh --build
```

## Useful Commands

```bash
# Pull pre-built images from Docker Hub
./scripts/pull-images.sh

# Build images locally from scratch
./scripts/pull-images.sh --build

# Tag images for Docker Hub
./scripts/tag-images.sh mohamedeshmawy

# Push images to Docker Hub (requires Docker Hub account)
./scripts/push-images.sh mohamedeshmawy

# Verify cluster health
./scripts/sanity-check.sh

# Stop the cluster (preserves data)
./scripts/stop-lab.sh

# Complete reset (removes all data)
./scripts/reset-lab.sh

# View logs
docker-compose logs -f namenode
docker-compose logs -f jupyter

# Access container shell
docker exec -it namenode bash
docker exec -it jupyter bash
```

## Troubleshooting

See `docs/TROUBLESHOOTING.md` for detailed solutions to common issues.

**Quick fixes:**

```bash

# Container issues
docker-compose down -v && ./scripts/start-lab.sh

# Port conflicts
docker-compose down
# Then restart Docker Desktop

# Out of memory
# Increase Docker Desktop memory to 8GB+
```

**Github Codespaces**
For making all ports public use this command:

````bash
for p in 4040 4041 5050 5432 8080 8031 8032 8042 8043 8030 8038 8888 9000 9033 9083 9864 9865 9866 9870 10000 10002 10800; do gh codespace ports visibility "$p:public" -c "$CODESPACE_NAME" || true; done
```# hadoop-spark
````
