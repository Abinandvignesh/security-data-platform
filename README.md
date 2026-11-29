# AWS Cybersecurity Data Platform

A hands-on Data Platform SRE interview lab: generate synthetic authentication events, stream them through Kafka and Flink, persist Iceberg tables on S3, query with Athena, and investigate failures using both service metrics and record-level evidence.

**Status: Day 1 Terraform and host bootstrap implemented.** AWS plan review, deployment, and learner validation are pending. The pipeline will run first on a single EC2 host with Docker Compose, with Minikube and Helm planned as a follow-on exercise.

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

Run the local checks and use the documented AWS plan procedure when the lab account and inputs are ready. Billable deployment and destruction require explicit approval and a reviewed Terraform plan.

## Repository evolution

The AWS modules and Docker host bootstrap are under [terraform/](terraform/). Workload directories will be introduced in their respective phases. See the [Day 1 runbook](docs/day-1-plan.md) for the Terraform inputs, validation commands, and approval boundary.
