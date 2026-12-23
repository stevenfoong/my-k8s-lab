# Shortcuts. Run from the repo root on the Linux box.
.PHONY: infra cluster nodes destroy ping

infra:      ## Build the AWS network, servers and load balancer (episode 2)
	terraform -chdir=terraform init -upgrade
	terraform -chdir=terraform apply

ping:       ## Check Ansible can reach all six nodes
	cd ansible && ansible all -m ping

cluster:    ## Install Kubernetes and Cilium (episode 3)
	cd ansible && ansible-playbook site.yml

nodes:      ## Show the cluster
	KUBECONFIG=$(CURDIR)/kubeconfig kubectl get nodes -o wide

destroy:    ## Delete everything in AWS (stops the cost)
	terraform -chdir=terraform destroy
