# Kubernetes on AWS, the hard(ish) way

A highly available Kubernetes cluster on six EC2 instances in the AWS Malaysia region (ap-southeast-5),
built with **Terraform** and **Ansible** and **kubeadm**, with **Cilium** for networking.
Made for learning, and recorded as a video series.

> **Cost warning:** about US$0.40 to 0.50 an hour while running. Run `terraform destroy` when you finish.
> Set an AWS budget alert before you start.

## What it builds

```
                     Internet (only your IP)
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
| Node setup and cluster bootstrap | Ansible + kubeadm | Episode 3 |
| Networking and traffic in | Cilium, Gateway API | Episode 4 |
| Storage | AWS EBS CSI driver | Episode 5 |
| Monitoring | Prometheus, Grafana | Episode 6 |
| Failure and upgrade tests | kubeadm | Episode 7 |
| GitOps | Argo CD | Episode 8 |

## Quick start (episode 2)

```bash
cd terraform
cp terraform.tfvars.example terraform.tfvars   # add your IP and SSH public key
terraform init
terraform plan
terraform apply
terraform output
# ... when finished:
terraform destroy
```

## Lab shortcuts (not production)

- Nodes are in public subnets, locked to one IP. Production: private subnets and a NAT gateway.
- Nodes can reach each other on any port. Production: only the ports Kubernetes needs.
- Every node has the EBS CSI permissions. Production: give them only to the driver (IRSA or Pod Identity).
- The load balancer hides the visitor's IP from apps.

## Videos

Links will be added as episodes are published.
