# Day 1: infrastructure and operational foundation

**Current status: plan only.** Terraform files, host bootstrap and containers described here do not exist yet. The next proposed phase is to implement and validate them locally, produce a scoped AWS plan when credentials are available, then obtain explicit approval before deployment. No commands in this document have been run against AWS.

## What to understand first

Terraform compares desired configuration with recorded state and actual resources, then proposes changes. Its state is sensitive and must be protected. A saved plan is tied to configuration/state at a point in time; review its account, region, replacements and deletions before applying. Docker shares the host kernel, CPU and disk: containers do not provide independent infrastructure failure domains. IAM answers who may perform an action; network rules answer whether a connection can reach a service. SSM provides authenticated administrative access over outbound connections without an inbound SSH port.

For a QRadar comparison, this host is a small appliance containing several event-pipeline roles. Unlike adding separate SIEM appliances, adding containers on it does not add host redundancy.

## Proposed deliverables and order

1. **Preflight and version lock (30–45 min).** Verify identity/account, available permissions and eu-west-1 quotas. Resolve current safe Terraform, AWS provider, Docker and Compose patches; freeze checksums/lock files. Ask for a budget notification address and desired operating schedule during this phase. No secrets go in variables or user data.
2. **Terraform modules (60–90 min).** Root composition under `terraform/`; small modules `network`, `compute`, `data` and `cost-controls`. Network creates a dedicated VPC/subnet, route table, internet gateway and S3 gateway endpoint. Compute creates SG, role/profile and encrypted EC2 volume with bootstrap. Data creates scoped S3 buckets, Glue database and Athena workgroup. Cost controls creates the approved budget/notifications. No imports of existing resources.
3. **Bootstrap and local validation (30–45 min).** Idempotent user data installs verified Docker/Compose, confirms SSM, configures log rotation and project directories. Add `.env.example`, safe Makefile targets and Terraform checks. Do not embed the Kafka or Flink phases into bootstrap. CI can run fmt/validate and secret checks without cloud credentials.
4. **Reviewable plan (30 min).** Initialize providers, validate, produce a saved plan and readable summary; inspect names, tags, costs, IAM, network exposure and all actions. Stop before applying and present the concrete plan for explicit approval, as required by the user's AWS safety instructions.
5. **Only after approval: deployment and manual acceptance (45–60 min).** Apply the reviewed plan; verify SSM, bootstrap, security, role and storage. Exercise one bounded memory failure and stop the lab after the session. If the plan changes materially, generate a new one and review it before apply.

Total estimate: 3–5 hours excluding account/permission troubleshooting. End after infrastructure validation; Kafka is Day 2.

## Proposed configuration

| Variable / setting | Initial value | Why / what to inspect |
|---|---|---|
| `aws_region` | `eu-west-1` | Keep services together in Ireland |
| `project_name`, `environment` | `security-data-platform`, `lab` | Dedicated scope and billing |
| `instance_type` | `t3.xlarge` | 4 vCPU, 16 GiB; burstable limitations |
| `root_volume_size_gib`, type | 50, gp3 | Encrypted, included performance; shared disk budget |
| AMI | Verified Canonical Ubuntu 24.04 amd64 | Freeze regional AMI ID in plan; no guessed ID |
| `cpu_credit_mode` | `standard` | Avoid surplus charges; observe possible throttling |
| VPC / subnet CIDR | `10.42.0.0/16`, `10.42.1.0/24` | Proposed only; check future network overlap |
| Ingress | None | SSM access only |
| Egress | HTTPS, required resolver/time paths | Verify package/registry and SSM access |
| Metadata | IMDSv2 required, hop limit 2 | Role credentials inside trusted containers |
| Encryption | EBS default AWS-managed key, S3 SSE-S3 | Avoid extra CMK administration/cost initially |
| Budget | $40/month part-time, recipient pending | Notification thresholds from cost document |
| Athena | Engine 3, encrypted enforced results, 1 GB/query cap | Limit accidental query scans |
| Tags | Project, Environment, Owner, ManagedBy, ExpiresOn | Scope and expiry review; configure Owner/date |

No EC2 key pair or inbound port 22. Use restrictive bucket policies with TLS and public-access blocks. Give EC2 only the project S3/Glue permissions and SSM functionality it needs. The deployment role is separate and will require scoped IAM creation/pass-role permissions; never attach AdministratorAccess as a troubleshooting shortcut.

Initial Terraform state may be local on an encrypted operator disk, ignored by Git, backed up securely, and used by one operator at a time. A remote state bucket needs its own bootstrap/state lifecycle and approval; add it when the learning benefit justifies it. Do not accidentally destroy the only state backup with the lab.

## Manual commands and expected results

Commands below are **future instructions**, not runnable project automation yet. Use a configured temporary-credential profile. Identity and inspection commands are read-only; never print credential values.

```bash
aws sts get-caller-identity --profile lab
aws configure get region --profile lab
terraform version
docker version
docker compose version
```

Expected: intended account/role, configured region (or explicitly supply eu-west-1), and the locked tool versions. A missing local Docker daemon does not block Terraform; Docker runtime acceptance is on EC2. `AccessDenied`, an unexpected account or expired session blocks cloud planning until resolved.

After Terraform code exists:

```bash
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init
terraform -chdir=terraform validate
AWS_PROFILE=lab terraform -chdir=terraform plan -var-file=lab.tfvars -out=lab.tfplan
terraform -chdir=terraform show -no-color lab.tfplan
```

Expected: formatting passes, provider checksums are locked, validation succeeds, and plan contains only dedicated project creations. `lab.tfvars` and plan remain ignored; commit a sanitized example and lock file. Planning can query AWS but does not authorize apply. Do not publish the plan unredacted: it may contain sensitive values. Record resource counts from the actual plan rather than guessing them now.

**Approval boundary:** present the saved plan's scope, estimated cost, IAM/network choices and evidence before running:

```bash
# Only after explicit approval of this saved plan:
AWS_PROFILE=lab terraform -chdir=terraform apply lab.tfplan
```

Proposed Terraform outputs: `instance_id`, region, bucket names, Glue database, Athena workgroup and budget name; no credentials. Set `LAB_INSTANCE_ID` to the verified project instance ID from those outputs.

```bash
aws ssm describe-instance-information --profile lab --region eu-west-1 \
  --filters "Key=InstanceIds,Values=$LAB_INSTANCE_ID"
aws ssm start-session --profile lab --region eu-west-1 --target "$LAB_INSTANCE_ID"
```

Expected: managed instance is `Online`; session opens without public SSH. Inside the host:

```bash
sudo cloud-init status --wait
sudo docker version
sudo docker compose version
free -h
df -h /
lsblk
sudo ss -lntup
```

Expected: cloud-init completes successfully, Docker server responds, Compose is v2, RAM/disk match instance sizing (usable filesystem space is lower), and no application listener is bound publicly. Cloud-init may report completed-with-errors: inspect `/var/log/cloud-init-output.log`, not just status text. Verify encryption through EC2 volume metadata; `lsblk` alone cannot prove EBS encryption. Confirm SG inbound rules are empty and metadata tokens required through AWS describe calls.

For later Grafana forwarding (after its phase is deployed):

```bash
aws ssm start-session --profile lab --region eu-west-1 \
  --target "$LAB_INSTANCE_ID" --document-name AWS-StartPortForwardingSession \
  --parameters '{"portNumber":["3000"],"localPortNumber":["3000"]}'
```

Expected: local `http://127.0.0.1:3000` reaches the host's loopback-bound Grafana. A tunnel opening does not prove the target app is running. Port-forward session payloads are not a substitute for application audit logs.

## Day 1 bounded failure exercise: container memory limit

After deployment, choose and record a verified Python 3.11 image digest as `LAB_PYTHON_IMAGE`. Run only a disposable lab container; do not stress the host. Check free memory first and abort if the host is already pressured. Keep a second SSM session open.

```bash
sudo docker run --name sdp-lab-oom --network none --memory 64m --memory-swap 64m \
  --cpus 0.25 --pids-limit 32 "$LAB_PYTHON_IMAGE" \
  python -c 'import time; time.sleep(2); x=bytearray(256*1024*1024); time.sleep(2)'
sudo docker inspect sdp-lab-oom --format '{{.State.ExitCode}} {{.State.OOMKilled}}'
sudo docker stats --no-stream
free -h
```

Expected on a working Linux cgroup setup: exit 137 and `OOMKilled=true`; the host and SSM stay responsive. If Python exits with `MemoryError` instead, record that outcome: exit 137 alone is not proof of an OOM kill. Inspect cgroup limits, Docker state and kernel logs (`sudo journalctl -k --since '-5 minutes'`). Explain why a JVM heap can fit while the process exceeds its limit through native memory. Recovery: remove the disposable container with `sudo docker rm sdp-lab-oom`. No event data exists yet; integrity verification is that project services/storage were untouched and the host remains healthy. Prevention: explicit limits, off-heap headroom, profiles and OOM alerts.

## Troubleshooting checkpoints

| Symptom | Investigation | Safe recovery |
|---|---|---|
| Instance absent from SSM | Role attachment, agent status/logs, DNS, clock, outbound 443 and route/IPv4 | Fix project bootstrap/role/network; no public SSH fallback |
| Terraform access denied | Inspect denied action, deployment role and account policies | Request only missing scoped permission; do not edit account-wide controls |
| Container AWS calls fail | IMDSv2 SDK support, hop limit, role policy, bucket policy | Correct specific dependency/policy without storing access keys |
| Docker installation fails | Cloud-init logs, HTTPS repository/GPG and package architecture | Correct pinned package/bootstrap; rerun idempotently |
| High CPU / slow startup | CPU credit balance, load, disk I/O and image extraction | Wait, stop competing profile or propose costed instance change |
| No budget email | Recipient, notification setup and billing delay | Verify delivery; keep manual cost review while investigating |

## Operations after deployment

Verify the instance ID, account and `Project` tag before stop/start. Starting stopped compute resumes billing and needs explicit approval if performed by the assistant. Stop workloads cleanly first; later phases need checkpoint/flush procedures.

```bash
aws ec2 describe-instances --profile lab --region eu-west-1 --instance-ids "$LAB_INSTANCE_ID" \
  --query 'Reservations[].Instances[].{ID:InstanceId,State:State.Name,Tags:Tags}'
aws ec2 stop-instances --profile lab --region eu-west-1 --instance-ids "$LAB_INSTANCE_ID"
aws ec2 wait instance-stopped --profile lab --region eu-west-1 --instance-ids "$LAB_INSTANCE_ID"
# When ready and authorized to resume billed compute:
aws ec2 start-instances --profile lab --region eu-west-1 --instance-ids "$LAB_INSTANCE_ID"
aws ec2 wait instance-running --profile lab --region eu-west-1 --instance-ids "$LAB_INSTANCE_ID"
```

Check SSM and pipeline acceptance after restart, not only EC2 state. Public address may change. EBS and S3 persist and remain billable.

Destruction is a separate approval, never implied by deployment approval:

```bash
AWS_PROFILE=lab terraform -chdir=terraform plan -destroy -var-file=lab.tfvars -out=destroy.tfplan
terraform -chdir=terraform show -no-color destroy.tfplan
# Only after explicit approval of this destruction plan:
AWS_PROFILE=lab terraform -chdir=terraform apply destroy.tfplan
```

Export needed incident evidence first. Nonempty S3 buckets should block deletion by default; inventory objects/versions and seek explicit scoped deletion approval rather than enabling `force_destroy`. Identify retained EBS, snapshots, S3 versions, logs, query results and any endpoint/address allocations. Verify the tagged inventory and subsequent billing view after teardown; Terraform success alone does not prove every cost is gone.

## Completion and interview review

- [ ] Exact pins, Terraform modules, examples and validation exist.
- [ ] Correct identity, scope, security posture and cost estimate reviewed.
- [ ] Saved plan explicitly approved before apply.
- [ ] SSM and Docker validated; bucket security, encrypted EBS, role access and budget checked.
- [ ] Bounded failure evidence captured; host still healthy.
- [ ] Stop/restart/residual costs explained; progress tracker updated.

Explain aloud: Why can a public-subnet host have no inbound access? Why does the instance role differ from the deployment role? What happens after T3 credits run out in Standard mode? What costs persist after stop? What failure can three containers on this host never tolerate? What does a successful Terraform apply fail to prove?
