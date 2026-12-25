# IaC check catalog (iac-scan area)

74 deterministic hardening checks for Terraform (AWS `aws_*`, GCP `google_*`)
and plain Kubernetes manifests, adapted from the `iac-hardening` server of
Mistral Vibe's `vibe-security` plugin (rule IDs, severities and titles via the
open-source port `norandom/opencode-potato`, Apache 2.0; full per-check
"look for / not a finding when / why / fix" text lives in that repo under
`opencode-plugin/assets/skills/potato-iac-vulnerability-scanning/references/`
— consult provider docs for the exact attribute names when applying a check).

Severity scale (IaC): **critical** = anyone on the internet or any cloud
account can reach an administrative service or data, or gets
administrator-level permissions, with nothing else in the way. **high** = one
more step (a compromised workload, a leaked low-privilege credential, a
misused endpoint) turns it into a breach or privilege escalation. **medium** =
defence in depth or detection is missing; no direct exposure on its own.
**low** = hygiene and resilience. "Internet" means `0.0.0.0/0` or `::/0`, or a
variable/local that resolves to it.

How to apply: inventory first (files, providers, resource types, k8s kinds,
modules local/remote, `count`/`for_each`/`dynamic` usage, parse errors), then
check one resource type at a time — list every resource of the type, open
each, apply every check for that type. Never judge from file names. Read
variables, `locals` and module inputs a value comes from before deciding; a
value you cannot resolve (variable without default, remote module, `for_each`
over input) is `unresolved` — report it only if the risky value is plausible,
and say what would settle it. Expand `count`/`for_each` over literal lists,
locals or defaulted variables and check every element. Apply "not a finding
when" judgement (a node agent, a public website bucket, a bastion) and record
intentional exceptions as `by-design` with the reason. Keep a coverage table:
for every resource type/kind a check covers, how many exist vs how many you
opened — counts must match before reporting. One finding per check and
resource; attach it to the resource that holds the risky attribute (the policy
document for an IAM statement, the node pool for node settings, the binding
for a grant). Never run `terraform`/`tofu`/`kubectl`/cloud CLIs; read-only,
no network, no credentials.

## AWS Terraform (28)

| ID | Severity | Condition |
| --- | --- | --- |
| AWS-NET-01 | critical | Administration ports (22/3389) open to the internet (security groups, SG rules, EKS node group remote access) |
| AWS-NET-02 | critical | All ports (`protocol = "-1"`, 0-65535) or data-service ports (3306, 5432, 1433, 1521, 6379, 11211, 9200, 27017, 2375-2376, 2379-2380, 10250, 21) open to the internet |
| AWS-NET-03 | medium | Network ACL allows administration or all ports from the internet |
| AWS-NET-04 | medium | Public IP addresses assigned automatically |
| AWS-NET-05 | medium | Default security group not locked down |
| AWS-NET-06 | medium | VPC without flow logs |
| AWS-S3-01 | critical | Bucket made public by ACL |
| AWS-S3-02 | medium | Bucket without a public access block |
| AWS-S3-03 | low | Bucket encryption, versioning or access logs not configured |
| AWS-DB-01 | critical | Database or data service reachable from the internet (`publicly_accessible`, open security groups) |
| AWS-ENC-01 | medium | Storage not encrypted at rest |
| AWS-ENC-02 | medium | Traffic not encrypted in transit |
| AWS-IAM-01 | critical | Administrator-equivalent permissions (`*:*` or AdministratorAccess) |
| AWS-IAM-02 | high | Wildcard action in a policy |
| AWS-IAM-03 | high | Privilege escalation or credential access without constraint (iam:PassRole, iam:CreateAccessKey, lambda:UpdateFunctionCode, ...) |
| AWS-IAM-04 | medium | Data or write access on every resource (`Resource = "*"` on data actions) |
| AWS-IAM-05 | critical | Role that anyone can assume (`Principal = "*"` / `AWS = "*"` in trust policy) |
| AWS-IAM-06 | low | Long-lived IAM users with direct permissions |
| AWS-RES-01 | critical | Resource policy open to everyone (bucket/key/queue/sns policies with `Principal = "*"`) |
| AWS-EC2-01 | high | Instance metadata v1 allowed (IMDSv1 not enforced to v2) |
| AWS-EC2-02 | high | Privileged container (ECS/EKS task or pod `privileged = true`) |
| AWS-EKS-01 | high | EKS API endpoint open to the internet |
| AWS-EKS-02 | medium | EKS secrets encryption or control-plane logging off |
| AWS-LAMBDA-01 | high | Function or API reachable without authentication (public function URL, open API Gateway) |
| AWS-ECR-01 | low | Image tags mutable or not scanned |
| AWS-LOG-01 | medium | CloudTrail incomplete (not multi-region, no log validation, not organization-wide) |
| AWS-LOG-02 | low | Service access logs off (S3/ELB/CloudFront access logging) |
| AWS-KMS-01 | low | KMS key rotation off |

## GCP Terraform (26)

| ID | Severity | Condition |
| --- | --- | --- |
| GCP-NET-01 | critical | Administration ports (22/3389) open to the internet (firewall rules) |
| GCP-NET-02 | critical | All ports or data-service ports open to the internet |
| GCP-NET-03 | medium | Default or legacy network used |
| GCP-NET-04 | low | Subnet without flow logs |
| GCP-PUB-01 | critical | Data or keys granted to a public principal (`allUsers` / `allAuthenticatedUsers` on buckets, secrets, KMS) |
| GCP-PUB-02 | high | Serverless endpoint invokable by anyone (Cloud Run/Functions `allUsers` invoker) |
| GCP-GCS-01 | medium | Bucket without public access prevention or uniform bucket-level access |
| GCP-GCS-02 | low | Bucket versioning or access logs off |
| GCP-SQL-01 | critical | Cloud SQL open to the internet (`authorized_networks = 0.0.0.0/0`) |
| GCP-SQL-02 | medium | Cloud SQL with a public IP or without TLS enforcement |
| GCP-REDIS-01 | medium | Memorystore without AUTH or in-transit encryption |
| GCP-IAM-01 | high | Basic roles granted (roles/owner, roles/editor, roles/viewer) |
| GCP-IAM-02 | high | Service account impersonation granted broadly (iam.serviceAccounts.getAccessToken on wide principals) |
| GCP-IAM-03 | high | Service account holds an administrator role |
| GCP-IAM-04 | critical | Workload identity federation without an attribute condition (any token from the provider can impersonate) |
| GCP-IAM-05 | medium | User-managed service account keys |
| GCP-GCE-01 | high | Default compute service account used by VMs/GKE nodes |
| GCP-GCE-02 | medium | VM with an external IP |
| GCP-GCE-03 | medium | Instance access hardening off (OS Login, blocking SSH keys) |
| GCP-GCE-04 | low | Shielded VM or IP forwarding settings |
| GCP-GKE-01 | high | Control plane reachable from anywhere (master authorized networks unset) |
| GCP-GKE-02 | high | Legacy authentication or metadata exposure (legacy ABAC, metadata concealment off) |
| GCP-GKE-03 | medium | Nodes with public IPs |
| GCP-GKE-04 | low | Cluster hygiene (legacy endpoints, dashboard, logging/monitoring) |
| GCP-LOG-01 | medium | Data Access audit logs not configured |
| GCP-KMS-01 | low | KMS key rotation or deletion protection off |

## Kubernetes (20) — plain manifests and Terraform `kubernetes_*`

Workloads: `Pod`, `Deployment`, `StatefulSet`, `DaemonSet`, `ReplicaSet`,
`Job`, `CronJob` (pod spec under `spec`, `spec.template.spec` or
`spec.jobTemplate.spec.template.spec`); check `containers`, `initContainers`
and `ephemeralContainers`. Pod-level `securityContext` applies to every
container unless the container's own overrides it. Terraform attribute names
are snake_case (`host_network`, `allow_privilege_escalation`,
`run_as_non_root`). Finding identity: `Kind/namespace/name` plus container
name in the evidence. Helm templates (`{{ }}`) are out of scope — skip and
list under "Not covered".

| ID | Severity | Condition |
| --- | --- | --- |
| K8S-POD-01 | critical | Privileged container (`securityContext.privileged: true`); not a finding for known node agents (CNI/CSI/monitoring) — lower to high with reason |
| K8S-POD-02 | critical | Container runtime socket mounted (hostPath `/var/run/docker.sock`, `/run/containerd/containerd.sock`, `/run/crio/crio.sock` or parents) |
| K8S-POD-03 | high | Host namespaces shared (`hostNetwork`/`hostPID`/`hostIPC: true`); node agents excepted — lower to medium with reason |
| K8S-POD-04 | high | Host filesystem mounted (any other hostPath; high when `/`, `/etc`, `/root`, `/home`, `/var/lib/kubelet`, `/proc`, `/sys` writable; medium for other read-only paths) |
| K8S-POD-05 | high | Dangerous capabilities added (`SYS_ADMIN`, `NET_ADMIN`, `SYS_PTRACE`, `SYS_MODULE`, `DAC_READ_SEARCH`, `BPF`, `PERFMON`, `ALL`) |
| K8S-POD-06 | medium | Privilege escalation not blocked (no `allowPrivilegeEscalation: false`) — report all containers of one workload as one finding |
| K8S-POD-07 | medium | May run as root (no `runAsNonRoot: true` / non-zero `runAsUser`, or `runAsUser: 0`) |
| K8S-POD-08 | medium | `hostPort` used |
| K8S-POD-09 | low | Container hardening missing (no `seccompProfile`, `runAsNonRoot`, dropped capabilities) |
| K8S-POD-10 | low | No resource requests or limits |
| K8S-POD-11 | low | Service account token mounted by default (`automountServiceAccountToken` not false where unneeded) |
| K8S-POD-12 | low | Image not pinned (`:latest` or no digest) |
| K8S-POD-13 | low | Secrets passed as environment variables (prefer secretKeyRef/volume) |
| K8S-NET-01 | medium | Service exposed outside the cluster without source restriction (LoadBalancer/NodePort without loadBalancerSourceRanges) |
| K8S-NET-02 | low | No NetworkPolicy in a multi-workload namespace |
| K8S-ING-01 | medium | NGINX ingress snippet annotations (configuration-snippet allows arbitrary nginx config) |
| K8S-RBAC-01 | high | Wildcards in a Role or ClusterRole (`verbs: ["*"]` or `resources: ["*"]`) |
| K8S-RBAC-02 | critical | Cluster-wide administrator granted broadly (cluster-admin to broad subjects) |
| K8S-RBAC-03 | high | Escalation-prone permissions (create pods, patch roles, impersonate, bind/escalate) |
| K8S-CTRL-01 | medium | Legacy cluster components deployed (dashboard, heapster, legacy APIs) |
