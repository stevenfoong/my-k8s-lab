# Episode 2 notes: building the AWS foundation with Terraform

Talking points for the recording. Not shown on screen.

## Before recording
- `terraform init` once, off camera (the provider download is slow and boring).
- Check the instance types are offered in all three zones (see SERIES-PLAN section 6).
- Have `terraform.tfvars` ready, but never open it on screen: it has your IPs.
- Record the terminal over SSH to the Linux box. Hide the box's Elastic IP in the prompt if it shows.
- Close the AWS console billing page and anything showing your account ID.

## Order on screen (about 15 to 20 minutes)
1. **Recap (30 s):** the diagram from episode 1. "Today we build everything below Kubernetes."
2. **versions.tf (1 min):** provider pinned; default tags. *Why tags: finding and cleaning up costs.* Show `make leftovers` at the end of the episode, after destroy, returning nothing.
3. **vpc.tf (3 min):** one subnet per zone. *Say the shortcut out loud:* public subnets to avoid NAT gateway cost; production would use private subnets.
4. **security.tf (4 min):** two groups, NLB and nodes. Only the allowed IPs get in (the Linux box and your laptop), using `for_each` over a list. Read the production port list in the comment.
5. **iam.tf (1 min):** why nodes need a role (EBS volumes in episode 5, SSM as a backup shell).
6. **ec2.tf (3 min):** spreading across zones with `count.index %`. *Explain the hop limit 2:* "I'll show what breaks without it in episode 5."
7. **nlb.tf (3 min):** one load balancer, three listeners. *Highlight `preserve_client_ip = false`:* the hairpin problem.
8. **Run it (3 min):** `plan`, then `apply` (speed up the wait). Show `terraform output`. SSH into cp-1 to prove it works.
9. **Close (30 s):** "Next time, Ansible turns these six empty servers into a Kubernetes cluster." Then `terraform destroy`, or keep it running if you're recording episode 3 straight after.

## Likely questions from viewers
- *Why run it from a Linux box?* Same as most teams: one place with the tools and an IAM role, no keys on laptops.
- *Why not EKS?* To learn what EKS hides. You'd use EKS in production most of the time.
- *Why not a module like terraform-aws-modules/vpc?* Writing it by hand shows every piece; in a real project the module is fine.
- *Why NLB, not ALB?* The Kubernetes API is plain TCP with its own TLS; an NLB passes it straight through.

## Things that may go wrong
- `InvalidParameterValue` or `Unsupported` for the instance type: not offered in that zone. Change the type in `terraform.tfvars`.
- SSH timeout from the laptop: its public IP changed. Update `allowed_cidrs` and apply again. (The box keeps its Elastic IP.)
- App target groups show **unhealthy**: expected until episode 4.
