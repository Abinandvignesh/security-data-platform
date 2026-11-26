# Data Platform SRE interview preparation

The goal is defensible hands-on understanding. Describe this as a synthetic, single-host learning lab and distinguish planned features from work you have actually tested. Do not imply that it reproduces Workday's internal architecture or that lab results establish production capacity.

## Explain the path in five minutes

An authentication generator creates repeatable inputs. Kafka partitions buffer and retain them for independent consumers and replay. Flink validates, normalizes and correlates event-time records using bounded state and checkpoints. Iceberg commits analytical table snapshots over S3 files; Glue locates the tables and Athena queries them. Batch jobs verify historical completeness and perform maintenance; orchestration schedules them. Reliability evidence comes from canaries, latency, lag, checkpoints and exact record reconciliation.

In SIEM terms, collection, parsing, correlation, offenses and historical search are split into independently observable components. Kafka is not an offense engine; Iceberg is not a low-latency inverted search index; a Flink checkpoint is not a Kafka replica.

## Technical practice map

| Area | Questions to answer aloud | Evidence / trade-off to discuss |
|---|---|---|
| AWS and Terraform | Why SSM? What is a public subnet? What is in Terraform state? | Route vs SG vs IAM; approved saved plan; sensitive state and drift |
| Linux/containers | Why OOM with heap below RAM? How do you distinguish CPU and disk pressure? | Native/Python memory, cgroups, page cache, throttling, I/O wait |
| Kafka KRaft | What does a controller do? Why is combined mode a lab compromise? | Metadata quorum vs partition leadership; host failure domains |
| Partitions and groups | What happens with 5 consumers and 3 partitions? Is order global? | Idle consumers, rebalances, key skew and partition-local order |
| Durability | Does `acks=all` prevent loss here? | One replica, ISR, transaction settings, disk/host loss |
| Offsets and replay | Commit before or after output? How reset a group safely? | Loss vs duplicate window, inactive group, dry run and isolated replay outputs |
| Flink state | How do keyed state and checkpoints differ from ordinary local variables? | State redistribution, operator IDs, restore compatibility and backend storage |
| Time | What closes a window? What if one partition is idle? | Event time vs processing time, watermark minimum and idleness |
| Detections | Is tumbling five minutes equivalent to any rolling five minutes? | Boundary false negatives; hopping approximation vs precise timers |
| Exclusions | Why preserve trusted events? | Detection suppression is different from data retention; auditable reasons |
| Exactly-once | Exactly once where, and under which failures? | Checkpoint-coordinated sink commits; no cross-system atomicity claim |
| Iceberg | Why not just write Parquet? | Snapshots, manifests, schema/partition evolution and atomic catalog pointer |
| Glue/Athena | Where are rows stored? Why can table discovery work while a query fails? | Catalog permissions vs S3 reads; engine feature restrictions |
| Spark | Why batch when streaming already processes records? | Independent historical checks, compaction and recomputation |
| Airflow | What happens when a task retries after output was committed? | Idempotent run IDs, output atomicity and bounded retries |
| Observability | How can every container be healthy while data is missing? | Canaries, freshness, dropped records, wrong offsets and stalled checkpoints |
| Capacity | How long to drain a backlog? | Backlog / (processing rate − arrival rate), only if processing exceeds arrival |
| Incident response | What evidence do you capture before restarting? | Timeline, offsets, checkpoint IDs, resource saturation and recent changes |

## Scenario drills

1. **Lag rises but CPU is low.** Establish offered load, per-partition lag and consumer membership; examine sink latency, backpressure, checkpoint duration, I/O and network. Low CPU can indicate blocked I/O, not spare usable capacity. Test one hypothesis at a time.
2. **No new Athena rows but Kafka is healthy.** Trace a canary ID through normalized data and Flink sink; inspect last successful checkpoint and Iceberg snapshot, Glue pointer, IAM failures and query predicates. Kafka group lag alone does not prove durable commits.
3. **Duplicates after restart.** Determine whether they are intentional input duplicates, producer retries, replay after a missing commit or duplicate sink writes. Compare attempt IDs, event IDs and source offsets. Define the deduplication horizon before promising uniqueness.
4. **Late attack across a window boundary.** Sketch event timestamps, arrival timestamps and watermark; test whether the rule means rolling or fixed window. Explain accepted lateness and the audit/reprocessing path for rejected late correlations.
5. **One hot source IP dominates.** Measure partition/key skew; adding consumers beyond partition count is insufficient. Explain why salting can break per-key correlation and why any sharding must preserve aggregation semantics.
6. **S3 access denied during commits.** Compare credentials and policies with the last working run, preserve pending data and checkpoint evidence, restore only scoped permissions and verify output IDs after recovery. Do not delete state as the first remedy.
7. **Production migration.** Separate broker/controller failure domains, replicate across AZs, establish durable state and HA coordination, introduce workload identity, TLS/authentication, tested backups and restore, capacity headroom and rolling upgrade procedures. Discuss added costs and operational complexity.

## Practice calculations

- At 100 events/s and 1 KiB/event, one full-copy stream is about 8.24 GiB/day before overhead. Two topics and retention copies must be budgeted separately.
- A backlog of 120,000 records, processing at 800/s while 200/s arrive, drains in roughly 200 seconds if those rates remain stable.
- A 99% availability target over 30 minutes permits roughly 18 seconds of failed one-second canary probes. Explain why short lab windows are noisy and cannot substitute for production SLO history.
- A five-minute window, 30-second lateness allowance and checkpoint-driven sink visibility produce different latency bounds from a stateless normalization job. State what timestamp starts each latency measurement.

## Incident story template

State the symptom and customer/data effect, then the relevant boundary, evidence, hypothesis, intervention, measured recovery and integrity result. Finish with one preventive change and its trade-off. Record actual numbers from experiments; do not invent impact or recovery metrics.

## First review questions

1. Why use a replayable Kafka log when events could be written directly to S3?
2. What does replication factor one mean for `acks=all`?
3. Which costs remain after stopping EC2?
4. Why must an allowlisted login still count in completeness reconciliation?
5. What evidence would convince you that a restored Flink job did not lose data?

Before reading notes, answer each in two minutes. After the relevant phase, repeat using your own commands and captured results. Day 14: deliver the architecture narrative, solve two incident scenarios and defend the cost/reliability compromises.
