# ADR 0001: single-host, phase-based learning platform

Date: 26 November 2026

Status: proposed for learner review; not deployed.

## Context

Two weeks of interview preparation require practical exposure to streaming, lakehouse operations and recovery without production-service costs. The initial host is constrained to 4 vCPU, 16 GiB RAM and 50 GiB disk. The learner must understand each component rather than receive an opaque full-stack deployment.

## Decision

Use Docker Compose on one Ubuntu EC2 host in eu-west-1 with dedicated networking, no inbound SG rules, outbound access through an internet gateway and auto-assigned IPv4, and SSM administration. Use S3, Glue catalog and Athena for durable storage and SQL. Deploy one combined KRaft broker/controller at replication factor one. Separate streaming, batch and orchestration execution using profiles. Use T3 Standard initially. Implement one learner-validated phase at a time.

## Alternatives considered

- Multi-AZ EC2/Kubernetes: realistic failure domains but more cost and setup before pipeline learning. Retain as system-design discussion and a later project.
- Managed Kafka/Airflow: reduces installation work but hides the operational behavior being practiced and increases baseline costs.
- Private subnet with NAT Gateway: simplifies egress but adds standing cost. Interface endpoints avoid NAT for selected AWS APIs but still cost money and do not solve arbitrary registry/package access.
- All-local platform: useful for unit tests, but does not teach real IAM/SSM/S3/Glue/Athena integration.
- Run everything at once: rejected due to predictable memory/CPU contention that obscures component-specific troubleshooting.

## Consequences

Affordable, inspectable implementation with deliberate availability limits. A host, disk or AZ failure can stop the entire streaming pipeline. Kafka acknowledgements and Flink checkpoints offer different guarantees; neither creates host redundancy. Batch profiles may require planned streaming pauses and those pauses must be visible in lab reports. Shared instance credentials limit workload isolation. Public addressing incurs a small charge despite closed inbound access.

## Revisit when

Measured working sets exceed the budget, sustained CPU throttling invalidates tests, event retention approaches disk limits, or the learner is ready to demonstrate actual broker/controller/host failover. Any expansion needs updated costs and explicit provisioning approval.
