# Fourteen-day learning roadmap

Use learning-day numbers rather than assuming a fixed interview date. Starting 26 November would place Day 14 on 9 December 2026; confirm actual availability before scheduling. Aim for 3–4 focused hours per day plus review. This is ambitious: a learning day can take multiple sessions. Do not compress recovery validation just to tick a date.

## Current progress

- [x] Inspect workspace: empty directory, no existing implementation or instructions.
- [x] Create persistent instructions, README, architecture, costs and interview guide.
- [x] Research and propose software compatibility matrix; distinguish unresolved gates.
- [x] Document Day 1 plan and initial architecture decision.
- [x] Learner selected Compose first and approved writing the Terraform modules.
- [x] Day 1 Terraform modules and Docker host bootstrap implemented.
- [x] Day 1 Compose file and bootstrap installation implemented.
- [ ] Learner verified that the installed Compose file validates on EC2 and lists zero services.
- [x] Day 1 Terraform validated locally with AWS provider 6.46.0. Formatting, configuration validation, two mocked plan tests and rendered bootstrap shell syntax passed.
- [ ] AWS plan generated and reviewed for a verified account.
- [ ] Explicit deployment approval received.
- [ ] Infrastructure deployed and learner validates Day 1.

The daily completion boxes track learner validation. For each day, record the commit or artifact, commands, expected versus actual results, failure evidence and a short explanation in your own words.

| Done | Day | Work and learning objective | Acceptance evidence / failure exercise |
|---|---|---|---|
| [ ] | 1 | Terraform, AWS identity, IAM, VPC/SSM, encrypted storage, Docker, budgets | Terraform modules and Docker bootstrap implemented. AWS plan review, approved deployment, learner SSM and Docker checks, and bounded memory-limit exercise pending. |
| [ ] | 2 | Kafka KRaft broker/controller, topics, keys, partitions, logs | Describe topics and offsets; stop broker and explain loss of availability |
| [ ] | 3 | Typed Python producer/consumer; deterministic fixtures and rates | Known input count/IDs, malformed/duplicate/late fixtures; bounded producer retries during broker stop |
| [ ] | 4 | Groups, commits, lag, replay, durability | Stop consumer, observe lag, restart and measure drain; replay into isolated output |
| [ ] | 5 | Flink JM/TM, SQL, Kafka connectors, source/sink | Known records traverse raw → normalized/DLQ; connector failure diagnosis |
| [ ] | 6 | YAML rules, trusted exclusions, event-time windows, state | Six detection cases and window-boundary fixtures; malformed/duplicate/late records accounted for |
| [ ] | 7 | Checkpoints, recovery, backpressure, state sizing | Kill TaskManager, restore checkpoint, reconcile outputs; overload and slow-sink comparison |
| [ ] | 8 | Iceberg/S3/Glue, Parquet, catalog vs files | Durable checkpoint and committed v2 table; isolated S3 access denial and recovery |
| [ ] | 9 | Athena, schema evolution, snapshots and freshness | Query named snapshot and add-column result; compare live container health with stale data |
| [ ] | 10 | Spark batch transforms, aggregation, compaction and quality | Read same table, verify unique IDs/completeness and before/after file counts; fail quality gate |
| [ ] | 11 | Airflow DAG dependencies, retry/backoff, idempotency | Scheduled bounded quality workflow; deliberately failed task retries without duplicate output |
| [ ] | 12 | Prometheus/Grafana, CloudWatch, SLIs/SLOs | Dashboard against known load and triggered alerts; synthetic canary detects halted pipeline |
| [ ] | 13 | Incident response, capacity and integrated failure drills | Incident timeline, measured recovery and exact missing/duplicate sets; bottleneck hypothesis tested |
| [ ] | 14 | Architecture defense and mock interview | Explain five-minute design, two troubleshooting scenarios and production migration trade-offs |

Basic metrics and data counters start when each component is introduced; Day 12 integrates dashboards and alerts rather than postponing all visibility until then.

## Required failure inventory

| ID | Experiment | Planned day | Completion evidence required |
|---|---|---:|---|
| F01 | Stop Kafka consumer | 4 | Lag grows while producer acknowledgements continue |
| F02 | Stop broker | 3 | Bounded retries, ambiguous acknowledgements identified |
| F03 | Restart consumer | 4 | Catch-up rate and exact input/output reconciliation |
| F04 | Overload pipeline | 7/13 | Offered vs accepted rate, resource bottleneck, backlog |
| F05 | Investigate Flink backpressure | 7 | Busy/backpressured/idle measurements and task chain diagnosis |
| F06 | Kill TaskManager | 7 | Failed tasks, restart timing, recovered state |
| F07 | Recover checkpoint | 7/8 | Checkpoint ID, restored offsets/state and sink verification |
| F08 | Controlled container OOM | 1/13 | Bounded test container OOMKilled, host stays responsive |
| F09 | Malformed JSON | 5/6 | DLQ error and raw-reference evidence, no silent loss |
| F10 | Duplicate events | 6 | Input duplicate rate, dedup horizon and offense stability |
| F11 | Late events | 6 | Inside/outside lateness behavior and persisted audit data |
| F12 | S3 permission failure | 8 | Dedicated test prefix/role or job; checkpoint/commit impact and rollback |
| F13 | Broken Airflow task | 11 | Retry timing, terminal failure and safe rerun |
| F14 | Slow downstream sink | 7/13 | Propagated pressure distinguished from source starvation |
| F15 | Completeness after recovery | 7–13 | Manifest-to-snapshot ID set differences and duplicates |

All are pending. Each runbook must define scope, preconditions, what is tested, abort threshold, expected behavior, metrics, troubleshooting commands, root-cause evidence, recovery steps, integrity verification and prevention. No host-wide stress, shared IAM edits or production data.

## Priority checkpoints

By Day 4: independently explain partitions, offsets and replay. By Day 7: demonstrate deterministic detections and recovery. By Day 9: demonstrate Kafka → Flink → Iceberg → Athena with reconciliation. If behind, use Days 10–11 to stabilize that path, then complete observability and recovery; retain Spark/Airflow as explicitly deferred work. Vector, Trino, OpenSearch, Nessie, Cassandra and Kubernetes expansion are outside the two-week critical path.

## Evidence entry template

```text
Day / phase:
Status: planned | implemented | user-validated
Commit or artifact:
Manual commands and expected output:
Actual output / bounded fixture IDs / snapshot / checkpoint:
Failure injected and isolation:
Diagnosis, recovery time and data integrity result:
Interview question answered in my own words:
Remaining issue and next approved phase:
```

## Follow-on deployment exercise

After the Compose pipeline passes end-to-end reconciliation and recovery checks, redeploy the pipeline on Minikube with Helm. Recheck the host memory budget, validate broker pod replacement and persistent volume reuse, recover Flink from its S3 checkpoint, and reconcile event and offense IDs. This follow-on is planned and learner validation is pending. The fourteen-day schedule stays focused on the Compose pipeline.
