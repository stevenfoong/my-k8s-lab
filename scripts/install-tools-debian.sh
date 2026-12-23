#!/usr/bin/env bash
# Install the lab tools on a Debian (12 or 13) or Ubuntu box:
# git, Terraform, AWS CLI v2, Ansible (+ amazon.aws), kubectl, Helm.
# Run as a normal user with sudo:   bash scripts/install-tools-debian.sh
set -euo pipefail

# Kubernetes client version. Match the minor version you install on the cluster.
# Check the current releases at https://kubernetes.io/releases/ before running.
K8S_MINOR="${K8S_MINOR:-v1.34}"

. /etc/os-release
CODENAME="${VERSION_CODENAME}"
ARCH_DEB="$(dpkg --print-architecture)"   # amd64 or arm64
ARCH_UNAME="$(uname -m)"                  # x86_64 or aarch64

echo "==> Base packages"
sudo apt-get update
sudo apt-get install -y git curl unzip gnupg ca-certificates jq pipx

sudo install -m 0755 -d /etc/apt/keyrings

echo "==> Terraform (HashiCorp apt repo)"
curl -fsSL https://apt.releases.hashicorp.com/gpg \
  | sudo gpg --dearmor --yes -o /etc/apt/keyrings/hashicorp.gpg
echo "deb [arch=${ARCH_DEB} signed-by=/etc/apt/keyrings/hashicorp.gpg] https://apt.releases.hashicorp.com ${CODENAME} main" \
  | sudo tee /etc/apt/sources.list.d/hashicorp.list >/dev/null

echo "==> kubectl ${K8S_MINOR} (Kubernetes apt repo)"
curl -fsSL "https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/Release.key" \
  | sudo gpg --dearmor --yes -o /etc/apt/keyrings/kubernetes.gpg
echo "deb [signed-by=/etc/apt/keyrings/kubernetes.gpg] https://pkgs.k8s.io/core:/stable:/${K8S_MINOR}/deb/ /" \
  | sudo tee /etc/apt/sources.list.d/kubernetes.list >/dev/null

sudo apt-get update
sudo apt-get install -y terraform kubectl

echo "==> AWS CLI v2"
if ! command -v aws >/dev/null; then
  tmp="$(mktemp -d)"
  curl -fsSL "https://awscli.amazonaws.com/awscli-exe-linux-${ARCH_UNAME}.zip" -o "${tmp}/awscliv2.zip"
  unzip -q "${tmp}/awscliv2.zip" -d "${tmp}"
  sudo "${tmp}/aws/install"
  rm -rf "${tmp}"
fi

echo "==> Helm"
if ! command -v helm >/dev/null; then
  curl -fsSL https://raw.githubusercontent.com/helm/helm/main/scripts/get-helm-3 | bash
fi

echo "==> Ansible (pipx) with boto3 for the AWS inventory"
pipx ensurepath
pipx install --include-deps ansible || pipx upgrade --include-injected ansible
pipx inject ansible boto3 botocore
export PATH="${HOME}/.local/bin:${PATH}"
ansible-galaxy collection install amazon.aws kubernetes.core

echo
echo "==> Installed versions"
git --version
terraform -version | head -1
aws --version
ansible --version | head -1
kubectl version --client
helm version --short
echo
echo "Done. Open a new shell (or run: source ~/.bashrc) so ~/.local/bin is on PATH."
