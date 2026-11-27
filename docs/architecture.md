# Proposed architecture

## Physical and logical boundaries

![Planned security data platform lab on EC2 with Kafka, Flink, Grafana, and AWS managed storage and analytics](architecture-diagram.png)

```mermaid
flowchart LR
    User[Operator with temporary AWS credentials] --> SSM[AWS Systems Manager]
    subgraph VPC[Dedicated VPC in eu-west-1]
      IGW[Internet gateway for outbound access]
      subgraph Host[One EC2 t3.xlarge - Ubuntu 24.04 - Docker Compose]
        P[Python synthetic producer] --> Raw[Kafka security.raw]
        Raw --> F[Flink validation and normalization]
        F --> DLQ[Kafka security.deadletter]
        F --> N[Kafka security.normalized]
        N --> D[Flink correlation and exclusions]
        D --> O[Kafka security.detections]
        N --> W[Flink Iceberg writer]
        O --> W
        A[Airflow] --> B[Spark batch and quality jobs]
        M[Prometheus] --> G[Grafana]
        F -. metrics .-> M
        D -. metrics .-> M
        W -. metrics .-> M
        Raw -. exporter .-> M
        E[Encrypted gp3 - Kafka and local state]
      end
      SSM -. shell and port forwarding .-> Host
      Host --> IGW
      EP[S3 gateway endpoint]
      Host --> EP
    end
    EP --> S3[S3 - Parquet, Iceberg metadata, checkpoints]
    W --> S3
    W --> Glue[AWS Glue Data Catalog]
    B --> S3
    B --> Glue
    Athena[Athena engine 3] --> Glue
    Athena --> S3
    CW[CloudWatch - EC2 and selected logs]
    Host -. metrics .-> CW
```

Arrows show logical dependencies, not public listeners. S3/Glue/Athena are regional managed services outside the host. Iceberg is a library/table format used by Flink and Spark, not an additional daemon. Jobs may share a Flink cluster; they are not each assigned a separate TaskManager by this diagram.

## Initial AWS decisions

- Dedicated VPC and one public subnet/AZ, internet gateway and auto-assigned IPv4. No inbound security-group rules, including SSH. Outbound HTTPS permits SSM, registries and AWS APIs; bootstrap package sources must use HTTPS or justify temporary HTTP egress. DNS resolution and time sync must work. S3 gateway endpoint avoids NAT and provides a scoped bucket path.
- Public subnet placement permits outbound access without a NAT Gateway. The host has a public address but services are not publicly reachable. A fully private subnet needs paid interface endpoints and a package/image distribution strategy; revisit for production.
- Bind user interfaces to `127.0.0.1` and access through SSM forwarding. Kafka uses Compose DNS internally; initially run producer/CLI inside the host network of containers to avoid advertised-listener mistakes. Inspect Docker bindings as well as security groups; do not rely on UFW alone.
- Require IMDSv2. Container SDK access may need response hop limit 2; this gives trusted containers access to the same instance role, not per-container IAM isolation. Scope the role to project bucket prefixes and Glue database. Use separate operator/deployment credentials. See [AWS metadata options](https://docs.aws.amazon.com/AWSEC2/latest/UserGuide/configuring-instance-metadata-options.html).
- Verify/install SSM Agent; local CLI requires the Session Manager plugin. SSM needs outbound service connectivity and both operator and instance IAM permissions. See [SSM prerequisites](https://docs.aws.amazon.com/systems-manager/latest/userguide/session-manager-prerequisites.html).
- Encrypt EBS, block S3 public access, require TLS and use SSE-S3 initially. Separate lakehouse, checkpoints and Athena-results buckets or tightly scoped prefixes; use project/account/region suffixes for global uniqueness. Do not apply generic object expiration to live Iceberg data or active checkpoints.
- Use Glue as the catalog without crawlers/managed ETL. Enforce Athena workgroup output location, encryption and a per-query scan limit. Avoid Lake Formation registration initially; pre-existing account defaults still need inspection.

## Memory, CPU and storage proposal

| Component | Container memory budget | Execution policy |
|---|---:|---|
| Kafka combined broker/controller | 2 GiB | Core; JVM heap below container limit |
| Flink JobManager | 1 GiB | Streaming profile |
| Flink TaskManager | 4 GiB | Streaming profile; start with 2 slots |
| Producer and exporters | 0.75 GiB | Core/observability |
| Prometheus and Grafana | 1.25 GiB | Observability; bounded retention |
| OS, Docker, filesystem cache, reserve | 4 GiB | Keep available |
| Spark | 3 GiB | Batch profile after pausing streaming |
| Airflow plus PostgreSQL | 2.5 GiB | Orchestration profile; do not add to full streaming load |

The streaming budget is about 13 GiB including reserve. These are planning limits, not measured working-set sizes. Batch/orchestration must replace workloads rather than all run together. Limit Spark to `local[2]` initially. Reserve native/off-heap/Python memory in Flink's process budget; slots are concurrency units, not dedicated CPU cores. T3 Standard avoids surplus credit charges but can throttle after credits are exhausted; monitor credit balance before diagnosing backpressure.

Start at 10 events/s and increase to 100 only after measuring. At 1 KiB/event, 100 events/s produces about 8.24 GiB/day per full-copy topic, before broker/index overhead. Raw plus normalized can consume over 16 GiB/day. Start with 6-hour time retention and 1 GiB per-partition byte retention (3 partitions = roughly 3 GiB/topic plus segment overhead); use the first reached limit and monitor free space. Kafka, images, logs, state and metrics share 50 GiB. Warn at 70% disk use, stop generators at 85%; bounded log rotation is mandatory.

## Kafka contract

| Topic | Purpose | Key | Initial partitions / replication | Retention proposal |
|---|---|---|---|---|
| security.raw | Replayable input including invalid records | source IP when available; fallback attempt ID | 3 / 1 | 6 h; 1 GiB/partition |
| security.normalized | Valid canonical audit events | source IP | 3 / 1 | 6 h; 1 GiB/partition |
| security.detections | Structured offenses | rule ID plus correlation key | 3 / 1 | 24 h; 256 MiB/partition |
| security.deadletter | Payload plus validation error and origin | origin partition/offset | 3 / 1 | 24 h; 256 MiB/partition |

Ordering is within a partition, not global or necessarily event-time order. Changing partition count can change key placement. Flink re-keys by username for account-targeted rules. Separate consumer groups enable independent normalization, detection, persistence and audit readers; members of one group share partitions.

Propose producer `acks=all`, idempotence enabled and bounded delivery timeout/retries. With replication factor 1 and `min.insync.replicas=1`, acknowledgements provide no replica failover protection. The single-node transaction and consumer-offset internal topics also need replication settings of 1. In production discuss three brokers, replication 3 and min ISR 2, plus controller quorum failure domains.

Manual consumers commit after successful processing; crashes between processing and commit can replay records. Flink restores source offsets from completed checkpoints. Transactional Kafka sinks need unique transaction IDs, suitable transaction timeout and `read_committed` readers. Exactly-once inside one supported sink does not create an atomic commit across Kafka and Iceberg. Producer idempotence does not remove intentional application duplicates or every replay across restarts.

## Processing and lakehouse contracts

Validate raw bytes before decoding into typed Flink SQL rows, preserving malformed input in the DLQ instead of silently ignoring parse errors. Add `run_id`, `attempt_id`, `schema_version`, ingestion time and source topic/partition/offset to the supplied event schema. An attempt ID identifies each intentional submission; duplicate event IDs identify repeated logical events. Retry the same attempt with the same identity.

Normalize all valid records, including trusted accounts/IPs. Apply detection exclusions downstream and record exclusion reasons. Begin with YAML-configured rules compiled into explicit filters, keys and windows; do not execute arbitrary expressions from YAML. A fixed five-minute tumbling window misses attacks across boundaries: use an explicitly documented hopping-window approximation or keyed timers for exact rolling five-minute semantics. Test boundary behavior. Distinct usernames, failures per username and duplicate IDs need separate state and thresholds. Use state TTL and bounded event-reference lists.

Propose 30-second out-of-order allowance, idle-partition handling and an explicit late-event audit path. Late data remains in normalized storage even if online correlation no longer accepts it. Offense IDs should be deterministic from rule version, key and window; offenses include severity, source IP, username (nullable for multi-user rules), event count, detection timestamp and relevant references.

Use Iceberg **format version 2**, Parquet, UTC timestamps and daily event-time partitions initially; avoid high-cardinality IP partitions. Glue holds catalog pointers; S3 contains data, manifests and metadata. Iceberg writer library versions are distinct from table-format versions. Athena documents its own feature limitations, including Glue optimistic locking and v2 tables; verify the actual shared feature subset before accepting interoperability. See [Athena Iceberg support](https://docs.aws.amazon.com/athena/latest/ug/querying-iceberg.html).

Checkpoint initially every 30 seconds to S3 once that phase is enabled; Flink's filesystem S3 plugin is separate from Iceberg's S3FileIO dependencies. Iceberg commits depend on successful checkpoints. Frequent commits improve visibility but create small files; Spark compaction and safe snapshot expiration come later. Avoid expiring snapshots/files referenced by active readers or recovery; orphan-file cleanup requires a conservative age threshold.

## Data reliability proposal

Evaluate these initial learning targets during declared 30-minute active lab runs, at baseline load after warm-up. Report injected-failure intervals separately and also retain full-run results; never hide failures in exclusions. These are proposed SLOs, not observed performance or production promises.

| SLI | Calculation | Initial target |
|---|---|---|
| Ingestion availability | Successful 1 Hz canary acknowledgements / scheduled canary attempts | ≥99% |
| Ingestion throughput | Broker-acknowledged attempts per elapsed second, compared to configured rate | ≥99% of offered baseline over 5 min |
| Processing latency | Normalized observation time minus ingestion time, histogram | p95 <5 s |
| Consumer lag | Per-partition log-end minus committed offset; separately inspect Flink source progress | No sustained >60 s catch-up estimate for 5 min |
| Processing failure rate | Unexpected failed valid records / valid input records | <0.1%; malformed test records tracked separately |
| Checkpoint success | Completed / terminal attempted checkpoints; monitor age since last success too | ≥99%; successful checkpoint age <120 s |
| Lakehouse end-to-end latency | First Athena-visible snapshot observation minus ingestion time | p95 <120 s, measured by bounded polling |
| Data completeness | Unique expected valid event IDs found in persisted snapshot / expected unique valid IDs | 100% after bounded run drains and commits |
| Freshness | Wall time minus latest persisted canary ingestion timestamp | <120 s while generator active |
| Detection latency | Offense visible time minus threshold-crossing event ingestion time | p95 <window-close delay + lateness +60 s |
| Duplicate rate | Extra persisted occurrences / total persisted rows | 0 after defined dedup horizon; injected input rate reported separately |

Counters must survive or be reconstructible after restarts; avoid event IDs as Prometheus labels. Persist a finite-run manifest. Reconcile attempted submissions into acknowledged, failed and ambiguous acknowledgements; an ack timeout does not prove absence. Compare observed raw attempt IDs, then valid versus rejected IDs. Valid events split into unique IDs and duplicate copies; trusted unique events still persist. Reconcile exclusions only in the detection branch. Compare exact sets at a named Iceberg snapshot after the watermark/checkpoint settles, not just totals. Missing IDs, unexpected IDs and duplicate copies are separate findings.

## Dependencies and risks

| Risk / dependency | Mitigation and acceptance evidence |
|---|---|
| Single broker, controller, disk and host | Document total outage on host failure; checkpoint and replay exercises do not demonstrate HA |
| Version/JAR conflict, Python wheels | Freeze a tested matrix; start SQL-first; dependency smoke test before detection logic |
| SSM/registry network or IAM failure | Day 1 connectivity checks and bootstrap logs; no automatic public SSH fallback |
| Container IMDS access | Verify role-based SDK calls without printing credentials; scope common host role |
| Glue/Lake Formation defaults | Inspect account behavior; never change shared settings to make the lab work |
| Heap, native memory, CPU credits, disk saturation | Profiles, process budgets, credit/disk metrics and controlled load ramps |
| Checkpoint/transaction timeout mismatch | Test restart with transactions and `read_committed` consumers; reconcile sinks independently |
| State growth and watermark stalls | TTL, cardinality measurement, idle-source handling, late-data tests |
| Too many small files or concurrent maintenance | Measure file sizes and commit latency; serialize maintenance initially |
| Two-week scope pressure | Deliver the core pipeline and evidence first; postpone optional engines and UI work |
