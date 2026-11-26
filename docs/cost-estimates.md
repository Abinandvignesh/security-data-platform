# Cost estimates and controls

Planning date: 26 November 2026. Currency: USD, excluding VAT, FX, support plans and account-specific discounts/credits. Region: eu-west-1. These are **budgeting assumptions, not a live AWS quote**. Official pricing pages were consulted; their dynamic regional tables did not establish every Ireland unit rate in this review. Reprice in AWS Pricing Calculator or the public Price List before deployment and attach that estimate to the reviewed plan.

## Baseline model

Assume Linux on-demand shared tenancy, one t3.xlarge, one auto-assigned public IPv4, 50 GiB gp3 at included performance, 20 GB average S3 storage, and 100 GB Athena scan per month. Two-week part-time means 6 h/day ×14 =84 running hours; storage exists for all 14 days. Continuous two weeks means 336 hours. A full month uses 730 hours.

| Item | Assumed rate | 14 days / 84 h compute | 14 days / 336 h compute | 730 h month |
|---|---:|---:|---:|---:|
| EC2 t3.xlarge | $0.1856/h, verify Ireland quote | $15.59 | $62.36 | $135.49 |
| Public IPv4 | $0.005/h while assigned | $0.42 | $1.68 | $3.65 |
| gp3 50 GiB | $0.088/GiB-month, regional assumption | $2.03 | $2.03 | $4.40 |
| S3 20 GB average | $0.023/GB-month, regional assumption | $0.21 | $0.21 | $0.46 |
| Base subtotal | Rounded | **$18.25** | **$66.28** | **$144.00** |

Storage proration above uses 336/730. Add a **$5–15 usage contingency** for the two-week lab (requests, query scans, logs, metrics and transfer), producing roughly **$23–34 part-time** or **$71–82 continuously**. For a full month, reserve roughly **$150–165** under the same low-volume assumptions. These ranges are not caps and do not include unbounded CPU credit charges or larger data retention.

## Variable charges and assumptions

- Athena SQL: assume $5/TB scanned; 100 GB is roughly $0.50 before per-query rounding/minimums. Parquet compression and partition predicates reduce scans. Propose a 1 GB per-query workgroup limit, then review whether test queries fit. See [Athena pricing](https://aws.amazon.com/athena/pricing/).
- S3 request costs depend strongly on checkpoint interval and small files. Illustrative rates of $0.005/1,000 PUT-like operations and $0.0004/1,000 GETs imply $0.50 for 100,000 writes and $0.04 for 100,000 reads; verify regional categories. 30-second checkpoints can generate many objects beyond event data. See [S3 pricing](https://aws.amazon.com/s3/pricing/).
- Glue catalog-only usage may fit included object/request allowances, but do not assume the allowance is unused elsewhere in the account. No Glue ETL jobs, crawlers, optimizers or statistics jobs in baseline. See [Glue pricing](https://aws.amazon.com/glue/pricing/).
- CloudWatch logs, custom metrics and alarms are separate usage charges. Use bounded log retention and few low-cardinality metrics; initially rely on local Prometheus for detailed pipeline telemetry. Treat the contingency as an allowance, not an exact CloudWatch estimate.
- T3 Unlimited can add $0.05 per surplus vCPU-hour for Linux. At 4 vCPUs, sustained high utilization can materially change the bill. Propose **Standard credit mode** initially: it trades bounded cost for throttling when credits run out. This is a performance limitation to observe, not free sustained CPU. See [T3 pricing and behavior](https://aws.amazon.com/ec2/instance-types/t3/).
- gp3 extra IOPS/throughput and snapshots are outside the base model. Stay at included performance initially. See [EBS pricing](https://aws.amazon.com/ebs/pricing/).
- IPv4 has an hourly charge. An auto-assigned address is normally released on stop; an allocated Elastic IP can keep costing money. No Elastic IP proposed. See [VPC pricing](https://aws.amazon.com/vpc/pricing/).
- Internet egress, cross-AZ traffic and registry behavior can add charges. Do not credit account free tiers in the baseline. Same-region services and one AZ reduce some transfer exposure but do not make every network path free.

## Guardrails

Propose a project-filtered $40 monthly budget for part-time work, with actual alerts at 50%, 80%, 100% and forecast alert at 100%; use $100 if choosing continuous two-week operation. Confirm recipient and account budget permissions before implementing. Tags: `Project=security-data-platform`, `Environment=lab`, `Owner=<owner>`, `ManagedBy=terraform`, `ExpiresOn=<review-date>`. Cost allocation tag activation and billing data can lag; verify coverage and review service-level spend as well.

**AWS Budgets is not a hard spending limit.** Notifications may lag. Confirm alerts reach the recipient; manually stop compute after sessions. Do not create budget actions that stop unrelated resources. Document any notification-related charges when configuring them. See [AWS Budgets pricing](https://aws.amazon.com/aws-cost-management/aws-budgets/pricing/).

## What remains billable when stopped

EC2 compute billing stops in the stopped state, but EBS volumes, snapshots, S3 objects/versions, retained query results, logs, custom metrics/alarms and any retained allocated IPv4/endpoints can continue to cost money. Glue requests and Athena queries can still incur charges without EC2 running. Stopping containers alone does not stop EC2 billing.

No NAT Gateway, paid interface endpoints, load balancer, customer-managed KMS key, MSK, MWAA or OpenSearch service is proposed. Each addition requires a new cost estimate and explicit approval. Local Spark/Airflow add CPU/memory demand and possibly runtime hours, not a managed-service fee. Trino/OpenSearch extensions may require a larger host.

Stop/start and reviewed destruction commands are in [Day 1 operations](day-1-plan.md#operations-after-deployment). Before deleting, decide what data/evidence to preserve; versioned objects and snapshots may survive stack teardown and need separately approved cleanup.
