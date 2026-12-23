# Episode 3 notes: a highly available cluster with Ansible and kubeadm

Could be one 20-minute video, or two: 3a "prepare the nodes", 3b "create the cluster".

## Before recording
- Infrastructure from episode 2 is running (`make infra`).
- Wait 2 to 3 minutes after `terraform apply`: the load balancer's DNS name needs time to work.
- `make ping` should show six green "pong" lines. Do this off camera first.
- Check the versions in `ansible/group_vars/all.yml` (Kubernetes one minor behind the latest).

## Order on screen
1. **Recap (30 s):** six empty servers. "Today they become one cluster."
2. **Inventory (2 min):** `inventory/aws_ec2.yml`. Ansible asks AWS for the servers by tag; no IPs typed. Show `ansible-inventory --graph`.
3. **site.yml (2 min):** the order of the plays is the story: prepare all, init one, join the rest, add networking.
4. **common role (2 min):** swap off, kernel modules, IP forwarding. *Why each one matters.*
5. **containerd role (2 min):** the cgroup driver. *"If containerd and the kubelet disagree, pods restart in a loop. This one line saves hours."*
6. **kube_packages (1 min):** pinned and held versions. *Why: no surprise upgrades; and episode 7 upgrades on purpose.*
7. **kubeadm config (3 min):** `controlPlaneEndpoint` is the load balancer; `kubernetesVersion` is pinned; pod range set so it doesn't overlap the VPC.
8. **Run `make cluster` (speed up):** pause at the moment the nodes show **NotReady**. *"This is normal: no network plugin yet."* Then Cilium installs and they turn **Ready**.
9. **Prove it (2 min):** `make nodes`; `kubectl get pods -A`; on a control plane node show the etcd members:
   `sudo crictl ps | grep etcd`
10. **Close:** "Six nodes, three zones, one cluster. Next time: how traffic gets in, with Cilium and Gateway API."

## Explain on camera
- **Why 3 control plane nodes:** etcd needs a majority. 3 nodes survive 1 failure.
- **What `kubeadm init` creates:** certificates in `/etc/kubernetes/pki`, static pod manifests in `/etc/kubernetes/manifests`, etcd.
- **`--upload-certs`:** the certificates are stored encrypted in the cluster for 2 hours so other control plane nodes can join.
- **Join tokens expire after 24 hours.** The playbook makes fresh ones every run.

## Things that may go wrong
- **`kubeadm init` times out waiting for the API:** the load balancer target is not healthy yet, or its DNS name doesn't resolve yet. Wait and rerun the playbook; it skips what's done.
- **Joining fails at random on control plane nodes:** check `preserve_client_ip = false` on the API target group (episode 2).
- **Pods use addresses in 10.0.0.0/8 and clash with the VPC:** Cilium's default range. We set `pod_cidr` to avoid it.
- **`containerd --version` is 1.x and kubeadm complains:** newer Kubernetes versions need containerd 2.x. Install it from Docker's apt repo (`containerd.io`) instead of Ubuntu's.
- **SSH asks for a password or is refused:** your private key isn't loaded. Run `ssh-add` or set `private_key_file` in `ansible.cfg`.
