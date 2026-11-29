# Software compatibility proposal

Research date: 26 November 2026. This is a documentation-backed candidate matrix, **not a runtime-tested bill of materials**. Pin images by digest, packages by exact patch and JARs by checksum during the relevant implementation phase. Recheck security advisories and maintenance status before freezing; availability of an old download is not evidence of support.

## Core candidate matrix

| Component | Proposed version / runtime | Compatibility rationale and remaining gate |
|---|---|---|
| Host | Ubuntu 24.04 LTS, amd64 | Use Canonical-owned eu-west-1 AMI; record resolved AMI ID in reviewed plan |
| Kafka | 4.3.1, KRaft, Java 17 | Official downloads list this release; verify image and bundled runtime, producer protocol and transaction tests with Flink connector |
| Flink | 1.20.5 LTS, Java 17 | Select the 1.20 line for explicit Kafka/Iceberg connector intersection; Iceberg 1.12 requires Java 17; use matching JVM across JM/TM |
| Flink Kafka connector | `org.apache.flink:flink-sql-connector-kafka:3.4.0-1.20` | Official connector matrix lists Flink 1.20.x; SQL bundle supplies client dependencies, do not replace its Kafka client JAR with broker JARs |
| PyFlink, when needed | `apache-flink==1.20.5`, Python 3.11 | Match cluster patch exactly; Python 3.11 is supported by 1.20 docs; verify published wheel and dependency resolution before building |
| Iceberg | 1.12.0, table format v2 | Published runtimes for Flink 1.20 and Spark 3.5; restrict table features to Athena-compatible subset |
| Flink Iceberg runtime | `org.apache.iceberg:iceberg-flink-runtime-1.20:1.12.0` | Use one engine-matched shaded runtime |
| AWS Iceberg bundle | `org.apache.iceberg:iceberg-aws-bundle:1.12.0` | Same Iceberg patch; GlueCatalog and S3FileIO; check SDK provider chain on instance role |
| Flink checkpoint S3 plugin | `flink-s3-fs-hadoop` 1.20.5 | Isolated plugin matching Flink; separate from Iceberg AWS bundle |
| Spark/PySpark | 3.5.7, Java 17, Scala 2.12, Python 3.11 | Spark docs support Java 17 and Python 3.8+; engine binary must match Scala artifact |
| Spark Iceberg runtime | `org.apache.iceberg:iceberg-spark-runtime-3.5_2.12:1.12.0` | Distinct artifact from Flink runtime; use matching AWS bundle |
| Athena | Engine 3 workgroup | AWS-managed patching; cannot pin underlying Iceberg library ourselves |
| Airflow | 3.4.0, Python 3.11 | Separate container/environment; use release constraints and verify provider/PostgreSQL compatibility on Day 11 |
| Terraform | 1.14.0 candidate | Exact release exists; recheck current security fixes before Day 1 lock |

Use Java 17 across the proposed JVM services, while keeping their dependencies isolated. Iceberg dropped Java 11 support in 1.11, so Flink's own Java 11 compatibility is insufficient for this combined stack. Kafka's broker JVM is not Flink's connector JVM. Ubuntu's default Python must not be substituted into a PyFlink 3.11 environment. Prefer Flink SQL for initial work, adding PyFlink only when state/control requirements justify it.

## Day 1 infrastructure pins

| Component | Selected version | Evidence and remaining validation |
|---|---|---|
| Terraform CLI | Configuration requires 1.11.1 or newer in the 1.x line | 1.11.1 is installed in the development workspace. Review the CLI patch against current security advisories before AWS use. |
| Terraform AWS provider | 6.46.0 | Locked to published release checksums. The Apple Silicon archive matched the release and registry digests, and local validation and mocked plans passed. [Provider release](https://releases.hashicorp.com/terraform-provider-aws/6.46.0/) |
| Docker Engine and CLI | `5:29.10.1-1~ubuntu.24.04~noble` | Noble amd64 package index. |
| Docker Compose plugin | `5.8.0-1~ubuntu.24.04~noble` | Noble amd64 package index. Uses the `docker compose` command. |
| Docker Buildx plugin | `0.39.1-1~ubuntu.24.04~noble` | Noble amd64 package index. |
| containerd.io | `2.4.2-4~ubuntu.24.04~noble` | Noble amd64 package index. |

The example pins the host packages. Bootstrap checks the repository key fingerprint and APT verifies its signed metadata and package hashes. Package availability was checked in the [official Docker Noble amd64 repository](https://download.docker.com/linux/ubuntu/dists/noble/pool/stable/amd64/). Dependency resolution, SSM Agent status and daemon startup remain EC2 acceptance checks. Resolve a regional AMI from [Canonical's SSM parameter](https://documentation.ubuntu.com/aws/aws-how-to/instances/build-cloudformation-templates/) and record the exact ID in the reviewed plan.

## Supporting components to freeze in their phases

AWS CLI v2 and Session Manager plugin, Python producer Kafka client, PostgreSQL 16.x for Airflow subject to its release matrix, Prometheus 3.x, Grafana 12.x and matching exporters still need exact pins or runtime verification in their phases. Record image digests and platform support before deploying workloads.

## Acceptance gates

1. Day 1: resolve exact Docker/Compose/Terraform/provider versions, verify signatures/checksums and commit provider lock. Record AMI owner and ID.
2. Day 2–3: start KRaft, produce/consume ordered keyed records, retry through a broker restart, and test transactional/read-committed behavior. Kafka protocol compatibility must be demonstrated, not inferred from identical version numbers.
3. Day 5: load exactly one Kafka connector and matching Flink runtime; execute bounded known-input SQL source/sink job. Confirm no linkage errors and all task processes use intended Java/Python versions.
4. Day 8: load Iceberg and AWS bundles; write a small v2/Parquet table through Glue with the role; checkpoint, restart and reconcile IDs. Verify checkpoints via Flink's S3 filesystem plugin separately.
5. Day 9: Athena reads that table, timestamps and snapshots correctly. Test add-column evolution; avoid unsupported features. This is a required interoperability gate, not a claim that all Iceberg 1.12 functionality works in Athena.
6. Day 10–11: Spark reads/writes the same table and compacts safely; Airflow constraints resolve, metadata DB migrations succeed, a retrying DAG runs idempotently. Keep Python environments separate.

## Official sources consulted

- [Flink downloads and connector compatibility](https://flink.apache.org/downloads/): 1.20 LTS patch and connector mapping.
- [Flink 1.20 Python installation](https://nightlies.apache.org/flink/flink-docs-release-1.20/docs/dev/python/installation/): supported Python versions.
- [Flink 1.20 Java compatibility](https://nightlies.apache.org/flink/flink-docs-release-1.20/docs/deployment/java_compatibility/): Java 17 runtime configuration.
- [Iceberg 1.11 migration requirements](https://iceberg.apache.org/blog/apache-iceberg-1.11.0-release/): Java 17 minimum carried into the proposed newer release.
- [Kafka downloads](https://kafka.apache.org/community/downloads/): broker releases; recheck release support at implementation.
- [Iceberg releases and engine artifacts](https://iceberg.apache.org/releases/): matching Flink/Spark runtimes and AWS bundle.
- [Iceberg Flink integration](https://iceberg.apache.org/docs/latest/flink/): integration setup; resolve to the selected release when freezing.
- [Spark 3.5.7 overview](https://spark.apache.org/docs/3.5.7/): Java/Python/Scala requirements.
- [Athena Iceberg restrictions](https://docs.aws.amazon.com/athena/latest/ug/querying-iceberg.html): engine feature boundary.
- [Airflow prerequisites](https://airflow.apache.org/docs/apache-airflow/stable/installation/prerequisites.html): Python and metadata database support; stable URLs can move.
- [Terraform 1.14.0 release](https://releases.hashicorp.com/terraform/1.14.0/): candidate binaries and checksums.

No image pulls, builds or integration tests have occurred in the planning phase. Resolve any unsupported candidate by updating this matrix and its dependent artifacts together before implementation.
