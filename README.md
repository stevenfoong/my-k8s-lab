# Kubernetes on AWS, the hard(ish) way

A highly available Kubernetes cluster on six EC2 instances in the AWS Malaysia region (ap-southeast-5),
built with **Terraform** and **Ansible** and **kubeadm**, with **Cilium** for networking.
Made for learning, and recorded as a video series.

> **Cost warning:** about US$0.40 to 0.50 an hour while running. Run `terraform destroy` when you finish.
> Set an AWS budget alert before you start.

## What it builds

```
                Internet (only the allowed IPs)
                              |
             AWS Network Load Balancer
             6443 -> control plane   80/443 -> workers
                              |
   zone a              zone b              zone c
   cp-1, worker-1      cp-2, worker-2      cp-3, worker-3
```

| Layer | Tool | Status |
|---|---|---|
| AWS network, servers, load balancer | Terraform | ✅ Episode 2 |
| Node setup and cluster bootstrap | Ansible + kubeadm | ✅ Episode 3 |
| Networking and traffic in | Cilium, Gateway API | Episode 4 |
| Storage | AWS EBS CSI driver | Episode 5 |
| Monitoring | Prometheus, Grafana | Episode 6 |
| Failure and upgrade tests | kubeadm | Episode 7 |
| GitOps | Argo CD | Episode 8 |

## Where to run it

Everything runs from a small **Linux box** (Debian or Ubuntu), for example an EC2 instance:

1. Give the box an **Elastic IP**, so its address never changes.
2. Give it an **IAM role** with [`docs/runner-iam-policy.json`](docs/runner-iam-policy.json), so no access keys are stored on it.
   The policy can manage EC2 and load balancers, but in IAM it can only create the `k8s-lab-*` node role with two AWS policies.
3. Clone this repo and install the tools:
   ```bash
   bash scripts/install-tools-debian.sh
   aws sts get-caller-identity   # proves the role works
   ```

## Quick start (episode 2)

```bash
bash scripts/configure.sh   # asks for IPs, SSH key, instance types, Kubernetes version
make infra                  # terraform init + apply
terraform -chdir=terraform output
# ... when finished:
make destroy
```

## Build the cluster (episode 3)

```bash
make ping      # six "pong" replies
make cluster   # Kubernetes + Cilium, about 10 minutes
make nodes     # all six nodes Ready
```

The admin kubeconfig is saved as `./kubeconfig` (ignored by git).

## Finding and cleaning up

- Every named resource starts with `k8s-lab-`, and everything is tagged `Project = k8s-lab`.
- Volumes created later by Kubernetes (episode 5) are tagged `Project = k8s-lab` too, but **Terraform does not manage them**.
  `make destroy` deletes them first (by deleting the PersistentVolumeClaims), then runs `terraform destroy`.
- After a destroy, run `make leftovers`. Anything it lists is still costing money.

## Lab shortcuts (not production)

- Nodes are in public subnets, locked to a short list of IPs. Production: private subnets and a NAT gateway.
- Nodes can reach each other on any port. Production: only the ports Kubernetes needs.
- Every node has the EBS CSI permissions. Production: give them only to the driver (IRSA or Pod Identity).
- The load balancer hides the visitor's IP from apps.
- Ansible skips SSH host key checks, because the servers are rebuilt often.
- The runner policy allows all of EC2 and load balancing. Production: narrow it further, or use separate accounts.

## Videos

Links will be added as episodes are published.
