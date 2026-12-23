#!/usr/bin/env bash
# Asks a few questions and writes terraform/terraform.tfvars for you.
# Also sets the Kubernetes version for Ansible and the install script.
#
#   bash scripts/configure.sh
#
# Safe to run again: the old terraform.tfvars is backed up first.
set -euo pipefail

cd "$(dirname "$0")/.."
TFVARS="terraform/terraform.tfvars"
GROUP_VARS="ansible/group_vars/all.yml"
INSTALL_SCRIPT="scripts/install-tools-debian.sh"

bold()  { printf '\033[1m%s\033[0m\n' "$*"; }
warn()  { printf '\033[33m! %s\033[0m\n' "$*"; }
ok()    { printf '\033[32m✓ %s\033[0m\n' "$*"; }

# ask "Question" "default" -> prints the answer
ask() {
  local question="$1" default="${2:-}" answer
  if [[ -n "$default" ]]; then
    read -r -p "$question [$default]: " answer
    echo "${answer:-$default}"
  else
    read -r -p "$question: " answer
    echo "$answer"
  fi
}

valid_ip() {
  local ip="${1%/32}" IFS=.
  [[ "$ip" =~ ^[0-9]{1,3}(\.[0-9]{1,3}){3}$ ]] || return 1
  for part in $ip; do (( 10#$part <= 255 )) || return 1; done
}

# Number of availability zones in the region that offer an instance type.
zones_offering() {
  aws ec2 describe-instance-type-offerings \
    --location-type availability-zone \
    --region "$1" \
    --filters "Name=instance-type,Values=$2" \
    --query 'length(InstanceTypeOfferings)' --output text 2>/dev/null || echo "?"
}

pick_instance_type() {
  local label="$1" default="$2" region="$3" type zones
  while true; do
    type="$(ask "$label instance type" "$default")"
    if ! command -v aws >/dev/null; then
      warn "AWS CLI not installed, so I can't check $type. Continuing." >&2
      echo "$type"; return
    fi
    zones="$(zones_offering "$region" "$type")"
    if [[ "$zones" == "?" ]]; then
      warn "Couldn't ask AWS (no credentials or role?). Continuing with $type." >&2
      echo "$type"; return
    elif (( zones >= 3 )); then
      ok "$type is offered in $zones zones" >&2
      echo "$type"; return
    else
      warn "$type is offered in only $zones zone(s) of $region. The lab needs 3. Try m7i-flex.large." >&2
      default="m7i-flex.large"
    fi
  done
}

echo
bold "=== Kubernetes lab setup ==="
echo "Press Enter to accept the value in [brackets]."
echo

# ---------- 1. IP addresses ----------
bold "1. Who may reach the lab"
detected_ip="$(curl -fsS --max-time 5 https://checkip.amazonaws.com 2>/dev/null | tr -d '[:space:]' || true)"
while true; do
  box_ip="$(ask "Public IP of THIS Linux box (should be its Elastic IP)" "$detected_ip")"
  valid_ip "$box_ip" && break
  warn "That doesn't look like an IPv4 address. Try again."
done
cidrs=("${box_ip%/32}/32")

echo "Other IPs, for example your laptop (find it at https://checkip.amazonaws.com)."
while true; do
  extra="$(ask "Another IP (Enter to finish)" "")"
  [[ -z "$extra" ]] && break
  if valid_ip "$extra"; then
    cidrs+=("${extra%/32}/32"); ok "Added ${extra%/32}/32"
  else
    warn "Not a valid IPv4 address, skipped."
  fi
done
echo

# ---------- 2. SSH key ----------
bold "2. SSH key Ansible uses to log in to the nodes"
key_file="$(ask "Public key file" "$HOME/.ssh/id_ed25519.pub")"
if [[ ! -f "$key_file" ]]; then
  if [[ "$(ask "$key_file not found. Create a new key now? (y/n)" "y")" =~ ^[Yy] ]]; then
    mkdir -p "$(dirname "$key_file")"
    ssh-keygen -t ed25519 -N "" -f "${key_file%.pub}" -C "k8s-lab-runner"
  else
    echo "Create a key first, then run this script again."; exit 1
  fi
fi
ssh_public_key="$(tr -d '\n' < "$key_file")"
ok "Using $key_file"
echo

# ---------- 3. Region and instance types ----------
bold "3. Region and servers"
region="$(ask "AWS region" "ap-southeast-5")"
cp_type="$(pick_instance_type "Control plane" "t3.medium" "$region")"
worker_type="$(pick_instance_type "Worker" "$cp_type" "$region")"
echo

# ---------- 4. Kubernetes version ----------
bold "4. Kubernetes version"
echo "Pick ONE minor version behind the latest at https://kubernetes.io/releases/"
echo "(so episode 7 can show an upgrade). Example: latest 1.35 -> enter 1.34"
current_minor="$(sed -n 's/^kubernetes_minor: *"\([0-9.]*\)".*/\1/p' "$GROUP_VARS")"
while true; do
  k8s_minor="$(ask "Kubernetes minor version" "${current_minor:-1.34}")"
  k8s_minor="${k8s_minor#v}"
  [[ "$k8s_minor" =~ ^1\.[0-9]+$ ]] && break
  warn "Use the form 1.34 (major.minor only)."
done
echo

# ---------- Summary ----------
bold "=== Summary ==="
echo "Allowed IPs     : ${cidrs[*]}"
echo "SSH key         : $key_file"
echo "Region          : $region"
echo "Control plane   : 3 x $cp_type"
echo "Workers         : 3 x $worker_type"
echo "Kubernetes      : $k8s_minor"
echo
[[ "$(ask "Write these settings? (y/n)" "y")" =~ ^[Yy] ]] || { echo "Nothing changed."; exit 0; }

# ---------- Write terraform.tfvars ----------
if [[ -f "$TFVARS" ]]; then
  backup="$TFVARS.bak.$(date +%Y%m%d-%H%M%S)"
  cp "$TFVARS" "$backup"
  ok "Old settings backed up to $backup"
fi

{
  echo "# Written by scripts/configure.sh on $(date '+%Y-%m-%d %H:%M'). Not committed to git."
  echo
  echo "allowed_cidrs = ["
  for c in "${cidrs[@]}"; do echo "  \"$c\","; done
  echo "]"
  echo
  echo "ssh_public_key = \"$ssh_public_key\""
  echo
  echo "region                      = \"$region\""
  echo "control_plane_instance_type = \"$cp_type\""
  echo "worker_instance_type        = \"$worker_type\""
} > "$TFVARS"
chmod 600 "$TFVARS"
ok "Wrote $TFVARS"

# ---------- Kubernetes version in Ansible and the install script ----------
sed -i "s/^kubernetes_minor: .*/kubernetes_minor: \"$k8s_minor\"/" "$GROUP_VARS"
sed -i "s/^K8S_MINOR=.*/K8S_MINOR=\"\${K8S_MINOR:-v$k8s_minor}\"/" "$INSTALL_SCRIPT"
ok "Kubernetes $k8s_minor set in $GROUP_VARS and $INSTALL_SCRIPT"

if [[ "$region" != "ap-southeast-5" ]]; then
  sed -i "s/^  - ap-southeast-5$/  - $region/" ansible/inventory/aws_ec2.yml
  ok "Region $region set in the Ansible inventory"
fi

if command -v kubectl >/dev/null; then
  installed="$(kubectl version --client -o json 2>/dev/null | sed -n 's/.*"minor": *"\([0-9]*\).*/\1/p' | head -1)"
  if [[ -n "$installed" && "1.$installed" != "$k8s_minor" ]]; then
    warn "kubectl on this box is 1.$installed. That works (one version apart is fine), or rerun: bash $INSTALL_SCRIPT"
  fi
fi

echo
bold "Next:"
echo "  make infra      # build AWS (type yes), then wait 2-3 minutes"
echo "  make ping       # six pong replies"
echo "  make cluster    # Kubernetes + Cilium"
echo "  make nodes"
echo "  make destroy    # when finished, to stop the cost"
