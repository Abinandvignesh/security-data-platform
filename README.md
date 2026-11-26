# AWS Cybersecurity Data Platform

A hands-on Data Platform SRE interview lab: generate synthetic authentication events, stream them through Kafka and Flink, persist Iceberg tables on S3, query with Athena, and investigate failures using both service metrics and record-level evidence.

**Status: planning complete; no infrastructure or pipeline deployed.** The workspace was empty on inspection on 26 November 2026. This is a single-host learning environment, not a highly available production platform. All architecture/configuration values below are proposals until their phase is implemented and validated.

## Start here

1. [Architecture and trade-offs](docs/architecture.md)
2. [Software compatibility proposal](docs/software-versions.md)
3. [Cost assumptions and shutdown costs](docs/cost-estimates.md)
4. [Detailed Day 1 plan](docs/day-1-plan.md)
5. [Fourteen-day roadmap and progress](docs/learning-roadmap.md)
6. [Interview practice](docs/interview-preparation.md)
7. [Initial architecture decision](docs/architecture-decisions/0001-single-host-lab.md)

[AGENTS.md](AGENTS.md) contains persistent mentoring, safety and engineering instructions.

## Planned platform

Python → Kafka KRaft → Flink → Iceberg/Parquet on S3, with Glue metadata and Athena queries. Spark supplies batch checks and maintenance; Airflow schedules them. Prometheus/Grafana expose throughput, lag, checkpoint health, freshness and completeness. Initial AWS footprint: one Ubuntu 24.04 `t3.xlarge`, 50 GiB encrypted gp3, dedicated VPC, instance IAM role and SSM access in Ireland (`eu-west-1`).

Kafka acts as a replayable event buffer; Flink performs normalization and correlation resembling parts of a SIEM event-processing tier; Iceberg is an analytical table format over object storage, not a SIEM search index. The learning goal is to explain and operate each boundary independently.

## Workflow

Read the phase explanation, inspect configuration, run commands manually, check expected data, inject one bounded failure, recover and explain the evidence. Each phase ends with learner validation before the next begins. Container health alone is not proof of pipeline health.

No cloud actions are needed to review these documents. Day 1 will create Terraform and host bootstrap code after plan review. Billable deployment and destruction require explicit approval and a reviewed Terraform plan.

## Repository evolution

Only documentation and secret-ignore rules exist today. The requested `terraform/`, `docker/`, `producer/`, `kafka/`, `flink/`, `iceberg/`, `spark/`, `airflow/`, `monitoring/`, `experiments/`, `runbooks/`, `incidents/`, `scripts/`, `tests/` and `.github/workflows/` directories will be created with their phases, along with `Makefile` and `.env.example`. This avoids implying that planned components are runnable. Two extra documents isolate version research and Day 1 procedures for easier review.
