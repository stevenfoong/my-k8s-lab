# Shortcuts. Run from the repo root on the Linux box.
REGION     ?= ap-southeast-5
PROJECT    ?= k8s-lab
KUBECONFIG := $(CURDIR)/kubeconfig
export KUBECONFIG

.PHONY: infra cluster nodes destroy ping leftovers

infra:      ## Build the AWS network, servers and load balancer (episode 2)
	terraform -chdir=terraform init -upgrade
	terraform -chdir=terraform apply

ping:       ## Check Ansible can reach all six nodes
	cd ansible && ansible all -m ping

cluster:    ## Install Kubernetes and Cilium (episode 3)
	cd ansible && ansible-playbook site.yml

nodes:      ## Show the cluster
	kubectl get nodes -o wide

destroy:    ## Delete Kubernetes-made volumes, then everything Terraform built
	@if [ -f "$(KUBECONFIG)" ] && kubectl get --raw /readyz >/dev/null 2>&1; then \
	  echo "==> Deleting PersistentVolumeClaims (their EBS volumes are not managed by Terraform)"; \
	  kubectl delete pvc --all --all-namespaces --wait --timeout=5m || true; \
	else \
	  echo "==> Cluster not reachable; skipping volume clean-up. Run 'make leftovers' afterwards."; \
	fi
	terraform -chdir=terraform destroy
	@rm -f "$(KUBECONFIG)"
	@echo "==> Done. Check with: make leftovers"

leftovers:  ## List anything tagged Project=$(PROJECT) still in AWS (should be empty after destroy)
	@echo "==> Resources tagged Project=$(PROJECT) in $(REGION) (the list can lag a few minutes after a delete):"
	@aws resourcegroupstaggingapi get-resources --region $(REGION) \
	  --tag-filters Key=Project,Values=$(PROJECT) \
	  --query 'ResourceTagMappingList[].ResourceARN' --output text | tr '\t' '\n' | sed 's/^/  /'
	@echo "==> EBS volumes tagged Project=$(PROJECT) (these cost money):"
	@aws ec2 describe-volumes --region $(REGION) \
	  --filters Name=tag:Project,Values=$(PROJECT) \
	  --query 'Volumes[].[VolumeId,State,Size,Tags[?Key==`Name`]|[0].Value]' --output table
	@echo "==> IAM role (global):"
	@aws iam get-role --role-name $(PROJECT)-node --query 'Role.Arn' --output text 2>/dev/null || echo "  none"
