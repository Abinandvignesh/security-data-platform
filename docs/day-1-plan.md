# Day 1: infrastructure and operational foundation

**Current status: Terraform modules and host bootstrap implemented and checked locally.** Terraform formatting and validation, two mocked plan tests, and rendered bootstrap shell syntax passed. A scoped AWS plan and learner validation are pending. Day 1 prepares the Docker Compose host and AWS resources. Kafka, Flink, and other workload containers arrive in their roadmap phases. Minikube and Helm are a follow-on after validating the Compose pipeline.

## What to understand first

Terraform compares desired configuration with recorded state and actual resources, then proposes changes. Its state is sensitive and must be protected. A saved plan is tied to configuration/state at a point in time; review its account, region, replacements and deletions before applying. Docker shares the host kernel, CPU and disk: containers do not provide independent infrastructure failure domains. IAM answers who may perform an action; network rules answer whether a connection can reach a service. SSM provides authenticated administrative access over outbound connections without an inbound SSH port.

For a QRadar comparison, this host is a small appliance containing several event-pipeline roles. Unlike adding separate SIEM appliances, adding containers on it does not add host redundancy.

## Proposed deliverables and order

1. **Preflight and version lock (30–45 min).** Verify identity/account, available permissions and eu-west-1 quotas. Resolve current safe Terraform, AWS provider, Docker and Compose patches; freeze checksums/lock files. Ask for a budget notification address and desired operating schedule during this phase. No secrets go in variables or user data.
2. **Terraform modules (60–90 min).** Root composition under `terraform/` wires the modules together. Network creates a dedicated VPC, public subnet, route table, internet gateway and S3 gateway endpoint. Compute creates the security group, instance role and EC2 host with an encrypted disk. Lakehouse creates S3 buckets, the Glue database and the Athena workgroup. Cost controls creates the budget when an approved recipient is configured.
3. **Bootstrap and local validation (30–45 min).** Idempotent user data installs verified Docker/Compose, confirms SSM, configures log rotation and installs the repository's `docker-compose.yaml` under `/opt/security-data-platform`. Terraform embeds the file in user data and bootstrap validates it with `docker compose config --quiet`. The Compose project has a stable name and an empty service map for Day 1. Kafka and Flink workload configuration belongs in their respective phases. Changes to the embedded file can trigger EC2 replacement under the current Terraform configuration, so check the plan before applying.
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
| Encryption | Account's default EBS encryption key, S3 SSE-S3 | Review the account's EBS key and its permissions during preflight |
| Budget | $40/month part-time, recipient pending | Notification thresholds from cost document |
| Athena | Engine 3, encrypted enforced results, 1 GiB/query cap | Limit accidental query scans |
| Tags | Project, Environment, LabScope, Owner, ManagedBy, ExpiresOn | Scope, budget filter and expiry review |

No EC2 key pair or inbound port 22. Use restrictive bucket policies with TLS and public-access blocks. Give EC2 only the project S3/Glue permissions and SSM functionality it needs. The deployment role is separate and will require scoped IAM creation/pass-role permissions; never attach AdministratorAccess as a troubleshooting shortcut.

Initial Terraform state may be local on an encrypted operator disk, ignored by Git, backed up securely, and used by one operator at a time. A remote state bucket needs its own bootstrap/state lifecycle and approval; add it when the learning benefit justifies it. Do not accidentally destroy the only state backup with the lab.

## Manual commands and expected results

Run from the repository root with a configured temporary-credential profile. Identity and AMI reads are read-only.

```bash
aws sts get-caller-identity --profile lab
terraform version
aws ssm get-parameter --profile lab --region eu-west-1 \
  --name /aws/service/canonical/ubuntu/server/24.04/stable/current/amd64/hvm/ebs-gp3/ami-id \
  --query Parameter.Value --output text
```

Copy `terraform/lab.tfvars.example` to `terraform/lab.tfvars`. Set the verified account ID, owner, review date, and returned AMI ID. Terraform matches the AMI against Canonical's owner ID and Ubuntu 24.04 amd64 image name. The provider refuses credentials for a different account. If you use another region, use its regional AMI. A missing local Docker daemon is fine because runtime acceptance is on EC2.

The budget defaults to disabled. To enable the `$40` monthly alert, confirm the recipient and verify that the `LabScope` user-defined cost allocation tag is already active. The filter matches the project, environment, and region in that tag. Terraform does not change tag activation or attach budget actions. Untagged charges can fall outside the alert, and AWS Budgets does not stop spending.

Run the local checks and then generate a plan:

```bash
terraform -chdir=terraform fmt -check -recursive
terraform -chdir=terraform init -backend=false -lockfile=readonly
terraform -chdir=terraform validate
terraform -chdir=terraform test
AWS_PROFILE=lab terraform -chdir=terraform plan -var-file=lab.tfvars -out=lab.tfplan
terraform -chdir=terraform show -no-color lab.tfplan
```

Expected: formatting passes, provider checksums are locked, validation and mocked tests succeed, and the AWS plan contains only dedicated project creations. `lab.tfvars` and plan remain ignored; commit a sanitized example and lock file. Planning can query AWS but does not authorize apply. Do not publish the plan unredacted: it may contain sensitive values. Record resource counts from the actual plan rather than guessing them now.

**Approval boundary:** present the saved plan's scope, estimated cost, IAM/network choices and evidence before running:

```bash
# Only after explicit approval of this saved plan:
AWS_PROFILE=lab terraform -chdir=terraform apply lab.tfplan
```

Terraform outputs: `instance_id`, region, bucket names, Glue database, Athena workgroup and budget name; no credentials. Set `LAB_INSTANCE_ID` to the verified project instance ID from those outputs.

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
sudo docker compose -f /opt/security-data-platform/docker-compose.yaml config --quiet
sudo docker compose -f /opt/security-data-platform/docker-compose.yaml config --services
sudo docker buildx version
free -h
df -h /
lsblk
sudo ss -lntup
```

Expected: cloud-init completes successfully, Docker server responds, the pinned Compose CLI plugin responds, RAM/disk match instance sizing (usable filesystem space is lower), and no application listener is bound publicly. Both Compose config commands exit successfully with no output for the Day 1 file. If validation fails, inspect `/var/log/cloud-init-output.log` and rerun `config --quiet` against the installed file to see the parser error. Verify encryption through EC2 volume metadata; `lsblk` alone cannot prove EBS encryption. Confirm SG inbound rules are empty and metadata tokens required through AWS describe calls.

From the operator shell, verify the planned network and storage controls using the Terraform outputs. These are read-only:

```bash
LAB_GROUP_ID=$(terraform -chdir=terraform output -raw security_group_id)
LAB_DATA_BUCKET=$(terraform -chdir=terraform output -json bucket_names | jq -r .data)
aws ec2 describe-security-groups --profile lab --region eu-west-1 --group-ids "$LAB_GROUP_ID" \
  --query 'SecurityGroups[0].{Ingress:IpPermissions,Egress:IpPermissionsEgress}'
aws ec2 describe-volumes --profile lab --region eu-west-1 \
  --filters "Name=attachment.instance-id,Values=$LAB_INSTANCE_ID" \
  --query 'Volumes[].{Encrypted:Encrypted,Type:VolumeType,Size:Size}'
aws s3api get-public-access-block --profile lab --region eu-west-1 --bucket "$LAB_DATA_BUCKET"
aws s3api get-bucket-encryption --profile lab --region eu-west-1 --bucket "$LAB_DATA_BUCKET"
```

Expected: empty ingress, IPv4 TCP 443 egress, encrypted 50 GiB gp3 at default settings, all four S3 public-access flags enabled, and AES256 default bucket encryption. Repeat the S3 reads for the Athena bucket. Validate Iceberg writes and Athena query results when the lakehouse workload is introduced.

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
| Docker installation fails | Cloud-init logs, HTTPS repository/GPG and package architecture | Check the signed repository and exact versions. Rerun the reviewed script on the host or review an EC2 replacement plan |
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

Export needed incident evidence first. The encrypted root volume is deleted on instance termination. Changes to bootstrap user data or the pinned AMI can replace the instance, so inspect the plan and preserve any local state before approving a replacement. Nonempty S3 buckets should block deletion by default; inventory objects/versions and seek explicit scoped deletion approval rather than enabling `force_destroy`. Identify retained EBS, snapshots, S3 versions, logs, query results and any endpoint/address allocations. Verify the tagged inventory and subsequent billing view after teardown; Terraform success alone does not prove every cost is gone.

## Completion and interview review

- [ ] Exact pins, Terraform modules, examples and validation exist.
- [ ] Correct identity, scope, security posture and cost estimate reviewed.
- [ ] Saved plan explicitly approved before apply.
- [ ] SSM and Docker validated; bucket security, encrypted EBS and role access checked. Budget notifications verified if enabled.
- [ ] Bounded failure evidence captured; host still healthy.
- [ ] Stop/restart/residual costs explained; progress tracker updated.

Explain aloud: Why can a public-subnet host have no inbound access? Why does the instance role differ from the deployment role? What happens after T3 credits run out in Standard mode? What costs persist after stop? What failure can three containers on this host never tolerate? What does a successful Terraform apply fail to prove?
