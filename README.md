# prom-mimir-iac

Terraform infrastructure for a Linode LKE cluster with long-term metrics using Prometheus + Grafana Mimir 3.0 + Grafana.

Mimir is deployed in **distributed mode** using the **Mimir 3.0 ingest storage architecture**: write and read paths are fully decoupled via Apache Kafka. Prometheus pushes metrics to Mimir's Distributor, which produces to Kafka. The Block Builder consumes from Kafka asynchronously and writes blocks to S3. Ingesters consume from Kafka independently to serve recent data queries.

## Architecture

```
                    ┌─────────────────────────────────────────────────────────┐
                    │                  Linode LKE Cluster                     │
                    │                                                         │
                    │  ┌────────────┐       ┌─────────────────────┐           │
                    │  │ Prometheus │──────►│     Distributor     │           │
                    │  └────────────┘       └──────────┬──────────┘           │
                    │                                  │ produce              │
                    │                       ┌──────────▼──────────┐           │
                    │                       │        Kafka        │           │
                    │                       │   (mimir-ingest)    │           │
                    │                       └────┬────────────┬───┘           │
                    │               consume      │            │ async         │
                    │               (recent)     │            │ consume       │
                    │                       ┌────▼────┐  ┌────▼─────┐         │
                    │                       │Ingester │  │  Block   │─────────┼──► AWS S3
                    │                       └────┬────┘  │  Builder │         │   (write)
                    │                            │       └──────────┘         │
                    │                            │                            │
                    │                            │ (recent data)              │
                    │  ┌──────────┐  ┌───────────▼─────────┐                  │
                    │  │ Grafana  │─►│   Query Frontend    │                  │
                    │  └──────────┘  │   + Querier         │                  │
                    │                └──────────┬──────────┘                  │
                    │                           │                             │
                    │                ┌──────────▼──────────┐                  │
                    │                │    Store Gateway    │──────────────────┼──► AWS S3
                    │                └─────────────────────┘                  │   (read)
                    │                                                         │
                    │  ┌─────────────────────────────────────────────────┐    │
                    │  │  Compactor                                      │────┼──► AWS S3
                    │  └─────────────────────────────────────────────────┘    │   (compact)
                    └─────────────────────────────────────────────────────────┘
```

### Mimir 3.0 Ingest Storage

The key change in Mimir 3.0 is the introduction of Kafka between the Distributor and Ingester, fully decoupling the write and read paths:

- **Write path**: Prometheus → Distributor → Kafka → Block Builder → S3
- **Read path**: Ingester consumes from Kafka (recent data); Querier merges Ingester + Store Gateway (historical)

When Kafka goes down, **writes fail but reads remain alive** — the Ingester's in-memory data and S3 blocks are unaffected.

### Mimir Components

| Component | Path | Role |
|---|---|---|
| **Distributor** | Write | Receives Prometheus remote_write and produces to Kafka |
| **Kafka** | Write / Read | Decoupling buffer between write and read paths, topic: `mimir-ingest` |
| **Block Builder** | Write | Asynchronously consumes from Kafka and writes blocks to S3 |
| **Ingester** | Read | Consumes from Kafka to serve recent data queries (does not write to S3 directly) |
| **Store Gateway** | Read | Reads historical blocks from S3 for long-range queries |
| **Compactor** | Read | Merges small blocks in S3 to speed up long-range queries |
| **Query Frontend** | Read | Query entry point; splits and caches requests before dispatching to Querier |
| **Querier** | Read | Merges results from Ingester (recent) and Store Gateway (historical) |

### Data Flow

**Write path:**
1. Prometheus scrapes metrics and pushes to Mimir Distributor via `remote_write`
2. Distributor produces records to Kafka `mimir-ingest` topic
3. Block Builder asynchronously consumes from Kafka and writes blocks to S3

**Read path:**
4. Ingester consumes from Kafka and holds recent data in memory for low-latency queries
5. Grafana queries Mimir Query Frontend → Querier, which merges:
   - Ingester → recent data (in-memory, from Kafka)
   - Store Gateway → historical data (S3 blocks)
6. Compactor periodically merges small blocks in S3

### Kafka Recovery

- Kafka uses a PVC (`linode-block-storage`, 10Gi) to persist topic metadata across restarts
- After a Kafka Pod restart, the `mimir-ingest` topic is preserved and Mimir resumes automatically
- After a **prolonged Kafka outage**, the Mimir Ingester must be restarted to re-initialize its Kafka consumer:
  ```bash
  task restart-ingester
  ```

## Prerequisites

- [Terraform](https://developer.hashicorp.com/terraform/install)
- [kubectl](https://kubernetes.io/docs/tasks/tools/)
- [Task](https://taskfile.dev/installation/)
- [AWS CLI](https://aws.amazon.com/cli/) (for S3 inspection)
- Linode API token
- AWS IAM credentials with S3 access

## Usage

```bash
# 1. Copy and fill in credentials
cp terraform.tfvars.example terraform.tfvars

# 2. Init and apply
terraform init
terraform apply

# 3. Set up kubeconfig
task kubeconfig
```

## Common Tasks

```bash
task kubeconfig               # Merge LKE kubeconfig into ~/.kube/config
task open-grafana             # Port forward Grafana to localhost:3000 and open browser
task open-prometheus-targets  # Port forward Prometheus and open /targets in browser
```

## Kafka Tasks

```bash
task kafka-topics             # List all Kafka topics
task kafka-status             # Show mimir-ingester-0 consumer group lag and offset
task kafka-offsets            # Show latest offset of mimir-ingest topic
task verify-ingest-storage    # Confirm Distributor is using ingest storage path (should be 1)
task restart-ingester         # Restart Mimir ingester (required after prolonged Kafka outage)
```
