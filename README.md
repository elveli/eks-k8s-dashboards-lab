# eks-k8s-dashboards-lab

Terraform lab that deploys three Kubernetes UIs - **Headlamp**, **Skooner**,
and **Radar** - plus a handful of sample workloads that give those dashboards
something to render: a healthy multi-tier app, some deliberately broken pods,
and a couple of batch jobs.

It runs against two interchangeable targets, selected by which directory you
run Terraform in:

- `envs/aws` - a cost-optimized EKS cluster (single NAT gateway, one SPOT
  node group)
- `envs/local` - the `docker-desktop` Kubernetes context on macOS, no AWS
  resources involved at all

The dashboard and sample-workload Terraform (`modules/dashboards`,
`modules/sample-apps`) is the exact same code on both targets - only
`modules/eks-cluster` (AWS-only) differs. Everything is reachable via
`kubectl port-forward` by default; there is no Ingress or LoadBalancer unless
you opt in.

This README is deliberately plain about what this is: a personal lab for
comparing three dashboards side by side, not a production reference
architecture.

## Contents

- [What this is not](#what-this-is-not)
- [Architecture](#architecture)
- [Quick start](#quick-start)
- [The three dashboards](#the-three-dashboards)
  - [Headlamp](#headlamp)
  - [Skooner](#skooner)
  - [Radar](#radar)
- [Sample workloads](#sample-workloads)
- [RBAC scope](#rbac-scope)
- [Cost (AWS target)](#cost-aws-target)
- [Local target](#local-target)
- [Repo layout](#repo-layout)
- [Makefile targets](#makefile-targets)
- [Sample output](#sample-output)
- [Known limitations](#known-limitations)
- [Screenshots](#screenshots)
  - [Headlamp](#headlamp-1)
  - [Skooner and Radar](#skooner-and-radar)

## What this is not

- Not multi-tenant, not behind SSO, not internet-facing by default.
- Not a Kubernetes Dashboard replacement recommendation - it's a comparison rig.
- The AWS target is not free. See [Cost](#cost-aws-target) below.
- Skooner is unmaintained upstream (see [Known limitations](#known-limitations)).

## Architecture

```mermaid
flowchart TB
    subgraph target["target = aws | local (directory choice: envs/aws or envs/local)"]
        direction TB
    end

    subgraph aws_only["envs/aws only"]
        vpc["VPC\n(terraform-aws-modules/vpc)\nsingle NAT gateway"]
        eks["EKS 1.36\n(terraform-aws-modules/eks)\naccess entries, not aws-auth"]
        nodes["Managed node group\nt3.medium SPOT, x86_64\ndesired=2 min=1 max=4"]
        ebs["EBS CSI driver + IRSA\ngp3 default StorageClass"]
        msaws["metrics-server\n(EKS-managed addon)"]
        vpc --> eks --> nodes
        eks --> ebs
        eks --> msaws
    end

    subgraph local_only["envs/local only"]
        dd["Docker Desktop\ndocker-desktop context\nhostpath default StorageClass"]
        mslocal["metrics-server\n(Helm, --kubelet-insecure-tls)"]
    end

    subgraph shared["Identical on both targets"]
        direction LR
        headlamp["Headlamp\nns: headlamp\nhelm, cluster-admin"]
        skooner["Skooner\nns: skooner\nvendored manifest, cluster-admin"]
        radar["Radar\nns: radar\nhelm, cluster-admin, auth=none"]

        subgraph demo["ns: demo"]
            frontend["podinfo frontend\n+ HPA"]
            backend["podinfo backend"]
            loadgen["load-generator"]
            redis["redis StatefulSet\n+ PVC"]
            frontend -->|"--backend-url"| backend
            loadgen -->|traffic| frontend
        end

        subgraph broken["ns: demo-broken\n(var.enable_chaos_workloads)"]
            crash["CrashLoopBackOff pod"]
            pull["ImagePullBackOff pod"]
            pending["unschedulable pod"]
            audit["no-limits, :latest pod"]
        end

        subgraph batch["ns: demo-batch"]
            cron["CronJob (2m)"]
            job["one-shot Job"]
        end
    end

    aws_only -.provides cluster.-> shared
    local_only -.provides cluster.-> shared

    you(("you\nkubectl port-forward")) --> headlamp
    you --> skooner
    you --> radar
```

## Quick start

```bash
# Local target - no AWS resources, no AWS credentials needed
make up-local

# AWS target - creates a VPC + EKS cluster, ~$4.60/day while running
make up-aws
```

Both leave your kubectl context pointed at the lab cluster. Then, in separate
terminals:

```bash
make dash-headlamp   # http://localhost:8081
make dash-skooner    # http://localhost:8082
make dash-radar      # http://localhost:9280
```

Headlamp and Skooner print a login token each time (1h TTL, minted fresh via
`kubectl create token` - never written to Terraform state). Radar needs no
token: it runs with `auth.mode=none`, which is only safe because it's bound
to localhost via port-forward (see [Radar](#radar) below).

```bash
make verify    # terraform validate + tflint on both envs, dashboard readiness
make destroy ENV=aws    # tear down the AWS target - see Cost for what this removes
```

## The three dashboards

| | Headlamp | Skooner | Radar |
|---|---|---|---|
| Good at | Extensibility - plugin marketplace, multi-cluster, resource editor, built-in AI assistant | Real-time simplicity - lightweight React SPA, fast to load, minimal config | Topology, cluster audit, and MCP - live traffic map, GitOps diffs, an actual AI-agent-facing API |
| Install path | Helm chart (`kubernetes-sigs.github.io/headlamp`) | Vendored manifest (no maintained chart - see below) | Helm chart (`skyhook-io.github.io/helm-charts`) |
| Maintained by | Kubernetes SIG (CNCF-adjacent) | Community, currently stale (last commit 2024-06-30) | Skyhook (commercial vendor, OSS core) |
| License | Apache-2.0 | Apache-2.0 | Apache-2.0 |
| Auth in this lab | ServiceAccount bearer token | ServiceAccount bearer token | none (localhost-only) |
| RBAC in this lab | cluster-admin | cluster-admin | cluster-admin |

All three are bound to `cluster-admin` in this lab - see
[RBAC scope](#rbac-scope) for why, and how to tighten it.

### Headlamp

```
helm repo add headlamp https://kubernetes-sigs.github.io/headlamp/
```

Chart `headlamp/headlamp` **0.44.0** (verified against the live Helm repo
index on 2026-08-12), deployed to its own `headlamp` namespace. Auth is a
ServiceAccount bearer token, minted on demand by `make dash-headlamp` -
`config.unsafeUseServiceAccountToken` is left `false`, so Headlamp always
requires the pasted-in token rather than auto-authenticating as its own pod.

### Skooner

**No maintained Helm chart exists.** The `skooner-k8s/skooner` GitHub org
publishes only raw manifests, and the repo's last commit was 2024-06-30 - over
two years stale. Third-party charts exist on ArtifactHub but are unaudited, so
per this lab's ground rules the upstream manifest was vendored instead:
`manifests/skooner/kubernetes-skooner.yaml`, pinned to commit `fdbfc1bc2`,
image pinned by digest (upstream publishes no version tags). See
[`manifests/skooner/SOURCE.md`](manifests/skooner/SOURCE.md) for the exact
diff from upstream, including a real bug fix (the stock manifest's
ClusterRoleBinding targets a ServiceAccount the Deployment never actually
mounts).

Applied via the `alekc/kubectl` provider (`kubectl_manifest`, not
`kubectl apply -f <url>` from Terraform).

Skooner's published image is **amd64-only** - verified with
`docker manifest inspect -v`. This is why the AWS node group stays on
`t3.medium` (x86_64) instead of Graviton, even though Headlamp and Radar both
publish arm64 images.

### Radar

```
helm repo add skyhook https://skyhook-io.github.io/helm-charts
```

Chart `skyhook/radar` **1.10.0** (verified against the live Helm repo index
on 2026-08-12), deployed in-cluster to its own `radar` namespace.
`rbac.viewRBAC=true` so the Access Control / blast-radius panels work.
`auth.mode=none` is set explicitly - **this is only safe because Radar is
exposed exclusively via `kubectl port-forward` bound to localhost** in this
lab. If you ever flip `enable_ingress` on for Radar, set `auth.mode` to
`oidc` or `proxy` first, or you'll be running an unauthenticated
cluster-admin API on the open internet.

Radar's built-in MCP server is on by default at `/mcp` on the same port. To
point Claude Code at it once you've run `make dash-radar`:

```bash
claude mcp add --transport http radar http://localhost:9280/mcp
```

Add `--no-mcp` to the container's args (or set `mcp.enabled: false` in the
Helm values in `modules/dashboards/radar/main.tf`) to disable it.

**Local-mode alternative**, no in-cluster deployment at all:

```bash
brew install skyhook-io/tap/radar
kubectl radar   # against whatever context is currently active
```

This runs Radar as a local binary against your current kubeconfig context
instead of a Deployment - useful for a quick look without touching the
cluster, or for pointing at a cluster you don't want to install anything
into.

## Sample workloads

`modules/sample-apps`, deployed to three namespaces:

**`demo`** - healthy multi-tier app
- `podinfo` frontend + backend (`ghcr.io/stefanprodan/podinfo:6.14.1`), frontend
  calls backend via `--backend-url=http://backend:9898/echo` - a real edge for
  Radar's topology view, not just two unrelated pods
- `redis` StatefulSet with a PVC (`gp3` on AWS, `hostpath` locally) -
  exercises the Storage views
- an HPA on the frontend (CPU target 50%, 2-6 replicas on AWS / 1-3 locally)
  plus a `load-generator` Deployment running 10 parallel request loops, so
  replica counts actually move
- `app.kubernetes.io/*` labels and resource requests/limits throughout

The HPA needs `metrics-server`, which neither target ships by default -
`modules/eks-cluster` installs it as an EKS-managed addon on `aws`;
`modules/metrics-server` installs it via Helm (with `--kubelet-insecure-tls`,
needed for Docker Desktop/kind's self-signed kubelet certs) on `local`.
Without it the HPA sits at `cpu: <unknown>/50%` forever.

**`demo-broken`** - gated behind `var.enable_chaos_workloads` (default `true`)
- `crashloop-demo` - exits 1 on a 5s timer
- `imagepull-demo` - references a tag that doesn't exist
- `unschedulable-demo` - requests 64 CPU cores, stays Pending
- `latest-no-limits-demo` - `nginx:latest`, no resource limits, no labels -
  bait for Radar's cluster audit

**`demo-batch`**
- `heartbeat` CronJob, every 2 minutes
- `one-shot-task` Job, runs once

Toggle the broken namespace without touching anything else:

```bash
make chaos-off ENV=local   # or ENV=aws
make chaos-on  ENV=local
```

## RBAC scope

All three dashboards' ServiceAccounts are bound to the `cluster-admin`
ClusterRole. This was a deliberate lab-wide choice (asked and confirmed
up front, not silently picked): everything is exposed exclusively via
`kubectl port-forward` to localhost, so the practical blast radius of a
leaked token is limited to whoever already has kubectl access to the
underlying cluster. `cluster-admin` also means every dashboard feature
(Headlamp's editor, Radar's remediation actions, Skooner's resource
mutation) works out of the box, with nothing silently disabled.

If you want to tighten this later:

- **Headlamp**: `clusterRoleBinding.clusterRoleName` in
  `modules/dashboards/headlamp/main.tf` (chart supports binding to any
  ClusterRole, e.g. the built-in `view`).
- **Skooner**: edit the `ClusterRoleBinding` in
  `manifests/skooner/kubernetes-skooner.yaml` directly.
- **Radar**: remove the extra `kubernetes_cluster_role_binding_v1` in
  `modules/dashboards/radar/main.tf` and tune the chart's own granular
  `rbac.*` flags instead (it's deliberately fine-grained - see the comments
  in that chart's `values.yaml`).

## Cost (AWS target)

Estimated **idle cost while `make up-aws` is running, ~$4.60/day (~$140/mo)**
in `us-west-2`, spot-price-dependent:

| Item | Rate | $/day |
|---|---|---|
| EKS control plane | $0.10/hr | $2.40 |
| NAT gateway (processing) | $0.045/hr | $1.08 |
| NAT gateway's public IPv4 | $0.005/hr | $0.12 |
| 2x t3.medium SPOT nodes | ~$0.019/hr each (observed) | $0.91 |
| EBS gp3 (node volumes + Redis PVC) | ~$0.08/GB-mo | ~$0.13 |
| **Total** | | **~$4.60** |

A NAT-free (VPC-endpoints-only) variant was considered and rejected: this
lab's Helm charts and images come from `ghcr.io`,
`kubernetes-sigs.github.io`, and `skyhook-io.github.io` - none of which are
AWS services a VPC endpoint can reach. Avoiding NAT entirely would mean
mirroring every external chart and image into ECR, which is out of scope for
a lab.

`make destroy ENV=aws` removes the VPC (including the NAT gateway and its
EIP), the EKS cluster, the node group, and any EBS volumes provisioned by the
`gp3` StorageClass (PVCs are deleted along with their namespace;
`reclaimPolicy: Delete` means the underlying volume goes with them). Verify
nothing billable is left with `make inventory`, or by hand:

```bash
aws eks list-clusters --region us-west-2
aws ec2 describe-nat-gateways --region us-west-2 --filter Name=state,Values=available
aws ec2 describe-addresses --region us-west-2
aws ec2 describe-volumes --region us-west-2 --filters Name=status,Values=available
aws elbv2 describe-load-balancers --region us-west-2
```

## Local target

Preflight (`make up-local` runs this automatically,
`scripts/preflight-local.sh`): Docker Desktop running, Kubernetes enabled,
at least 6 GB memory / 4 CPUs allocated to Docker Desktop. Fails with a fix
hint (which Docker Desktop settings screen to open) if any check doesn't
pass.

Uses Docker Desktop's built-in `hostpath` default StorageClass in place of
`gp3`, and scales replica counts / resource requests down (see
`modules/sample-apps/locals.tf`) so the whole lab fits comfortably.

**`kind` fallback**: if you'd rather not use Docker Desktop's built-in
cluster, `kind create cluster --name dashlab` gives you a context you can
point `envs/local`'s `kube_context` variable at instead
(`terraform apply -var kube_context=kind-dashlab`). `kind` doesn't ship a
default StorageClass with dynamic PVC provisioning out of the box on all
setups - install
[rancher/local-path-provisioner](https://github.com/rancher/local-path-provisioner)
first and set `storage_class_name` accordingly if Redis's PVC stays Pending.

## Repo layout

```
├── Makefile
├── README.md
├── envs/
│   ├── aws/         # backend, tfvars, provider config for target=aws
│   └── local/        # provider config for target=local (no AWS provider)
├── modules/
│   ├── eks-cluster/     # AWS-only: VPC, EKS, node group, EBS CSI IRSA
│   ├── dashboards/
│   │   ├── headlamp/
│   │   ├── skooner/
│   │   └── radar/
│   └── sample-apps/     # demo, demo-broken, demo-batch
├── manifests/skooner/    # vendored, commit-SHA-pinned
└── scripts/              # preflight, port-forward + token helpers, verify
```

## Makefile targets

| Target | Does |
|---|---|
| `make up-aws` | `terraform apply` in `envs/aws`, then points kubectl at the new cluster |
| `make up-local` | Runs preflight checks, then `terraform apply` in `envs/local` |
| `make dash-headlamp` | Port-forward :8081, mint a token, print the URL |
| `make dash-skooner` | Port-forward :8082, mint a token, print the URL |
| `make dash-radar` | Port-forward :9280, print the URL (no token) |
| `make token DASH=headlamp\|skooner\|radar` | Mint a fresh token without touching port-forwarding |
| `make chaos-on ENV=aws\|local` | Enable `demo-broken` (default `ENV=local`) |
| `make chaos-off ENV=aws\|local` | Disable (destroy) `demo-broken` |
| `make verify` | `terraform validate` + `tflint` on both envs, dashboard readiness check |
| `make status` | Live overview: nodes, pods in every lab namespace, HPA state |
| `make pods` | Pods in just the lab's namespaces (filters out unrelated cluster noise) |
| `make nodes` | `kubectl get nodes -o wide` |
| `make ports` | Local port map for the three dashboards, plus any port-forwards currently running |
| `make context ENV=aws\|local` | Switch kubectl's current context to that target's cluster (default `ENV=local`) |
| `make env` | Show the active `ENV` |
| `make env ENV=aws\|local` | Persist `ENV` for `chaos-on`/`chaos-off`/`context`/`destroy`/`inventory` (stored in `.current-env`, gitignored) |
| `make inventory` | List this lab's tagged AWS resources (NAT/EIP/EBS/LB/VPC) - confirms `make destroy` left nothing billable |
| `make destroy ENV=aws\|local` | Tear down that target (default `ENV=local`, or whatever `make env` last set) |

## Sample output

`make status`, `make ports`, `make context`, and `make inventory` against a
live `make up-aws` run - nodes, pods per lab namespace, HPA state, active
port-forwards, and the AWS resources `make inventory` checks for after a
`make destroy`:

```
$ make status
==> Context: dashlab

==> Nodes:
NAME                                         STATUS   ROLES    AGE   VERSION               INTERNAL-IP    EXTERNAL-IP   OS-IMAGE                        KERNEL-VERSION                           CONTAINER-RUNTIME
ip-10-42-11-148.us-west-2.compute.internal   Ready    <none>   28m   v1.36.2-eks-254016e   10.42.11.148   <none>        Amazon Linux 2023.12.20260803   6.18.39-79.141.amzn2023.x86_64 (amd64)   containerd://2.2.5+unknown
ip-10-42-29-111.us-west-2.compute.internal   Ready    <none>   28m   v1.36.2-eks-254016e   10.42.29.111   <none>        Amazon Linux 2023.12.20260803   6.18.39-79.141.amzn2023.x86_64 (amd64)   containerd://2.2.5+unknown

==> Pods in headlamp:
NAME                        READY   STATUS    RESTARTS   AGE   IP           NODE                                         NOMINATED NODE   READINESS GATES
headlamp-5cbbd68c9c-t8lz4   1/1     Running   0          29m   10.42.4.82   ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>

==> Pods in skooner:
NAME                       READY   STATUS    RESTARTS   AGE   IP           NODE                                         NOMINATED NODE   READINESS GATES
skooner-657649cc8c-78dpx   1/1     Running   0          30m   10.42.1.76   ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>

==> Pods in radar:
NAME                     READY   STATUS    RESTARTS   AGE   IP           NODE                                         NOMINATED NODE   READINESS GATES
radar-6d79d4cdd7-fkvzh   1/1     Running   0          29m   10.42.0.76   ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>

==> Pods in demo:
NAME                             READY   STATUS    RESTARTS   AGE   IP            NODE                                         NOMINATED NODE   READINESS GATES
backend-84f7665f47-jclk6         1/1     Running   0          30m   10.42.4.0     ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>
frontend-5f9fc7dd5d-k9wrs        1/1     Running   0          30m   10.42.14.45   ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>
frontend-5f9fc7dd5d-tvqvk        1/1     Running   0          30m   10.42.12.97   ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>
load-generator-f94c4684b-xc52c   1/1     Running   0          30m   10.42.3.82    ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>
redis-0                          1/1     Running   0          27m   10.42.24.57   ip-10-42-29-111.us-west-2.compute.internal   <none>           <none>

==> Pods in demo-broken:
NAME                    READY   STATUS             RESTARTS         AGE   IP            NODE                                         NOMINATED NODE   READINESS GATES
crashloop-demo          0/1     Error              10 (6m50s ago)   30m   10.42.0.211   ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>
imagepull-demo          0/1     ImagePullBackOff   0                30m   10.42.13.96   ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>
latest-no-limits-demo   1/1     Running            0                30m   10.42.3.6     ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>
unschedulable-demo      0/1     Pending            0                30m   <none>        <none>                                       <none>           <none>

==> Pods in demo-batch:
NAME                       READY   STATUS      RESTARTS   AGE     IP            NODE                                         NOMINATED NODE   READINESS GATES
heartbeat-29777160-9tszf   0/1     Completed   0          8m35s   10.42.18.65   ip-10-42-29-111.us-west-2.compute.internal   <none>           <none>
heartbeat-29777162-2hwgl   0/1     Completed   0          6m35s   10.42.18.65   ip-10-42-29-111.us-west-2.compute.internal   <none>           <none>
heartbeat-29777164-4qq4r   0/1     Completed   0          4m35s   10.42.18.65   ip-10-42-29-111.us-west-2.compute.internal   <none>           <none>
heartbeat-29777166-cg6dk   0/1     Completed   0          2m35s   10.42.18.65   ip-10-42-29-111.us-west-2.compute.internal   <none>           <none>
heartbeat-29777168-z4rcf   0/1     Completed   0          35s     10.42.18.65   ip-10-42-29-111.us-west-2.compute.internal   <none>           <none>
one-shot-task-2pnmn        0/1     Completed   0          30m     10.42.0.12    ip-10-42-11-148.us-west-2.compute.internal   <none>           <none>

==> HPA:
NAME       REFERENCE             TARGETS       MINPODS   MAXPODS   REPLICAS   AGE
frontend   Deployment/frontend   cpu: 6%/50%   2         6         2          28m

$ make ports
Headlamp  http://localhost:8081  (make dash-headlamp)
Skooner   http://localhost:8082  (make dash-skooner)
Radar     http://localhost:9280  (make dash-radar)

Currently running:
user             31481   0.0  0.1 36655988  41268 s002  S+    6:45AM   0:02.22 kubectl -n headlamp port-forward svc/headlamp 8081:80

$ make context
Switched to context "dashlab".
Current context: dashlab

$ make inventory
==> Region: us-west-2 | cluster name: dashlab | filtering by tag Project=eks-k8s-dashboards-lab

==> EKS cluster:
----------------------------------
|         DescribeCluster        |
+---------+----------+-----------+
|  name   | status   |  version  |
+---------+----------+-----------+
|  dashlab|  ACTIVE  |  1.36     |
+---------+----------+-----------+

==> NAT gateways (available/pending):
-----------------------------------------------------------------
|                      DescribeNatGateways                      |
+------------------------+------------+-------------------------+
|           ID           |   State    |          VpcId          |
+------------------------+------------+-------------------------+
|  nat-09da0f68e3fce4ec1 |  available |  vpc-054489eda0556e3df  |
+------------------------+------------+-------------------------+

==> Elastic IPs:
--------------------------------------------------------------------------------
|                               DescribeAddresses                              |
+-----------------------------+------------------------------+-----------------+
|        AllocationId         |        AssociationId         |       IP        |
+-----------------------------+------------------------------+-----------------+
|  eipalloc-0180314ff6b85a6f6 |  eipassoc-0924ea64fa341ac97  |  54.187.247.101 |
+-----------------------------+------------------------------+-----------------+

==> EBS volumes (this lab's PVCs, by kubernetes.io/cluster/dashlab tag):
-----------------------------------------------------
|                  DescribeVolumes                  |
+------------------------+-------+---------+--------+
|           ID           | Size  |  State  | Type   |
+------------------------+-------+---------+--------+
|  vol-00cce2a0a05992054 |  1    |  in-use |  gp3   |
+------------------------+-------+---------+--------+

==> Load balancers:

==> VPCs:
--------------------------------------------------------
|                     DescribeVpcs                     |
+---------------+-------------------------+------------+
|     CIDR      |           ID            |   State    |
+---------------+-------------------------+------------+
|  10.42.0.0/16 |  vpc-054489eda0556e3df  |  available |
+---------------+-------------------------+------------+

==> If everything above is empty, nothing from this lab is billable in us-west-2.
==> (A KMS key for the EKS cluster's envelope encryption goes into ~30-day pending-deletion, not immediate deletion - that's expected and has no ongoing charge beyond the key itself, which AWS does not bill for while pending deletion.)
```

## Known limitations

- **Skooner is unmaintained upstream** (no commits since 2024-06-30, no
  maintained Helm chart, amd64-only image). It still works, but treat it as
  the least future-proof of the three.
- **`kubernetes_manifest` was deliberately avoided** in favor of typed
  `kubernetes_*_v1` resources (and `kubectl_manifest` for the vendored
  Skooner YAML): `kubernetes_manifest` needs a live connection to the
  cluster's OpenAPI schema at *plan* time, which breaks on a genuinely
  from-scratch `terraform apply` where the cluster doesn't exist yet. Typed
  resources don't have that problem.
- **No remote Terraform backend by default** - state is local
  (`envs/*/backend.tf` has a commented-out S3 example). Fine for a
  single-user lab; switch before sharing this with a team.
- **No ArgoCD/Flux, OpenCost, Hubble/Cilium, or oauth2-proxy** - these were
  offered as optional extras and declined for this pass. Radar's GitOps and
  cost views, and the live traffic view, will be empty until one of those is
  added.
- **Redis's PVC is a plain `kubernetes_persistent_volume_claim_v1`, not a
  StatefulSet `volume_claim_template`** - deliberately. A real
  `make destroy ENV=aws` run orphaned a 1Gi gp3 EBS volume: Terraform doesn't
  track `volume_claim_template`-derived PVCs as managed resources, so it had
  no way to wait for the underlying disk to actually finish deleting before
  tearing down the node group that runs the EBS CSI controller. An explicit
  PVC resource fixes this by construction (Terraform now owns its
  delete-and-wait lifecycle, ordered correctly before `modules/eks-cluster`)
  and this was confirmed mechanically on the local target - but the AWS-specific
  race (real EBS deletion latency vs. node group teardown timing) wasn't
  re-verified against a second live AWS run. Run `make inventory` after your
  first `make destroy ENV=aws` to confirm it holds; it should reasonably
  hold at that.

## Screenshots

### Headlamp

Captured against a live `make up-aws` run.

**Overview** - cluster-wide CPU/memory/pod/node usage, plus a live events
feed filtered to warnings-only (47), dominated by the `demo-broken`
namespace's intentional failures (`BackOff`, `FailedScheduling`,
`ImagePullBackOff`) alongside one real one - the `demo` frontend's HPA
failing to fetch CPU metrics before `metrics-server` finished warming up:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/main.jpg"><img src="docs/images/main.jpg" alt="Headlamp cluster overview" width="100%"></a>

**Map**, grouped by namespace and filtered to `Status: Error or Warning` -
the `demo-broken` namespace's pods are flagged, everything else is clean:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/map.jpg"><img src="docs/images/map.jpg" alt="Headlamp map view grouped by namespace" width="100%"></a>

**Nodes** - the two `t3.medium` SPOT nodes, and a detail panel for one of
them showing uptime, CPU/memory/pod/ephemeral-storage usage, and its
EKS/topology labels (`eks.amazonaws.com/capacityType: SPOT`, AZ, instance
type):

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/node.jpg"><img src="docs/images/node.jpg" alt="Headlamp node detail panel" width="100%"></a>

**Workloads overview** - the health rollup (pods, deployments, statefulsets,
daemonsets, replicasets, jobs, cronjobs) that surfaces `demo-broken`'s impact
on the pod success rate, with the full workload table beneath it:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/workloads.jpg"><img src="docs/images/workloads.jpg" alt="Headlamp workloads overview" width="100%"></a>

**Pods** - all 30 pods in the lab, including completed `heartbeat` CronJob
runs in `demo-batch` and the `redis-0` StatefulSet pod:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/pods.jpg"><img src="docs/images/pods.jpg" alt="Headlamp pods list" width="100%"></a>

**Deployments** - `headlamp`, `radar`, and `skooner` themselves alongside the
`demo` app tier (`frontend`, `backend`, `load-generator`) and cluster
add-ons (`ebs-csi-controller`, `metrics-server`, `coredns`):

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/deployments.jpg"><img src="docs/images/deployments.jpg" alt="Headlamp deployments list" width="100%"></a>

**Services** - ClusterIPs and label selectors for all three dashboards plus
the `demo` namespace's `frontend`/`backend`/`redis` services:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/services.jpg"><img src="docs/images/services.jpg" alt="Headlamp services list" width="100%"></a>

**Endpoints** - resolved pod addresses backing each service:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/endpoints.jpg"><img src="docs/images/endpoints.jpg" alt="Headlamp endpoints list" width="100%"></a>

**Custom Resources** - CRDs installed by the VPC CNI / EKS networking
add-ons (`ENIConfig`, `SecurityGroupPolicy`, `ClusterNetworkPolicy`, etc.),
not anything this lab defines itself:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/custom-resources.jpg"><img src="docs/images/custom-resources.jpg" alt="Headlamp custom resources list" width="100%"></a>

**Service Accounts** - one per workload, plus the `default` SA Kubernetes
creates in every namespace:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/service-accounts.jpg"><img src="docs/images/service-accounts.jpg" alt="Headlamp service accounts list" width="100%"></a>

**Roles & ClusterRoles** - EBS CSI, CoreDNS, metrics-server, and VPC CNI
system roles. The `cluster-admin` ClusterRole each dashboard binds to (see
[RBAC scope](#rbac-scope)) doesn't show up as its own entry here since it's
built into every cluster, not something this lab creates:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/roles.jpg"><img src="docs/images/roles.jpg" alt="Headlamp roles list" width="100%"></a>

**Pod detail: `redis-0`** - labels, the owning `StatefulSet`, node
placement, and the default `NoExecute` tolerations Kubernetes adds
automatically (300s grace period before eviction on node loss):

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/redis-pod.jpg"><img src="docs/images/redis-pod.jpg" alt="Headlamp redis-0 pod detail panel" width="100%"></a>

**Namespace detail: `demo`** - no ResourceQuota or LimitRange set, and the
five running pods (`redis-0`, `backend`, two `frontend` replicas,
`load-generator`) with live CPU/memory:

<a href="https://github.com/elveli/eks-k8s-dashboards-lab/blob/master/docs/images/namespace-pods.jpg"><img src="docs/images/namespace-pods.jpg" alt="Headlamp demo namespace detail panel" width="100%"></a>

### Skooner and Radar

_(coming soon)_
