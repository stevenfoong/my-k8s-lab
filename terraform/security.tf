# Two security groups:
#   nlb   - what the allowed IPs (your Linux box, your laptop) may reach through the load balancer
#   nodes - the six EC2 instances

resource "aws_security_group" "nlb" {
  name        = "${var.cluster_name}-nlb"
  description = "Kubernetes API and app traffic from allowed IPs only"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.cluster_name}-nlb" }
}

resource "aws_security_group" "nodes" {
  name        = "${var.cluster_name}-nodes"
  description = "Kubernetes nodes"
  vpc_id      = aws_vpc.this.id

  tags = { Name = "${var.cluster_name}-nodes" }
}

# ---------- Load balancer: inbound from the allowed IPs ----------

resource "aws_vpc_security_group_ingress_rule" "nlb_api" {
  for_each = toset(var.allowed_cidrs)

  security_group_id = aws_security_group.nlb.id
  description       = "Kubernetes API (kubectl)"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 6443
  to_port           = 6443
}

resource "aws_vpc_security_group_ingress_rule" "nlb_http" {
  for_each = toset(var.allowed_cidrs)

  security_group_id = aws_security_group.nlb.id
  description       = "Apps over HTTP"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
}

resource "aws_vpc_security_group_ingress_rule" "nlb_https" {
  for_each = toset(var.allowed_cidrs)

  security_group_id = aws_security_group.nlb.id
  description       = "Apps over HTTPS"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

# The control plane nodes reach the API through the load balancer too
# (kubeadm uses it as the cluster endpoint), so the nodes must be allowed in.
resource "aws_vpc_security_group_ingress_rule" "nlb_api_from_nodes" {
  security_group_id            = aws_security_group.nlb.id
  description                  = "Kubernetes API from the nodes themselves"
  referenced_security_group_id = aws_security_group.nodes.id
  ip_protocol                  = "tcp"
  from_port                    = 6443
  to_port                      = 6443
}

resource "aws_vpc_security_group_egress_rule" "nlb_all" {
  security_group_id = aws_security_group.nlb.id
  description       = "Forward to targets and run health checks"
  cidr_ipv4         = var.vpc_cidr
  ip_protocol       = "-1"
}

# ---------- Nodes ----------

# Lab shortcut: nodes may talk to each other on any port.
# Production would list them: 6443 (API), 2379-2380 (etcd), 10250 (kubelet),
# 10257/10259 (controller manager/scheduler), 8472/udp (Cilium VXLAN),
# 4240 (Cilium health), 4244 (Hubble).
resource "aws_vpc_security_group_ingress_rule" "nodes_self" {
  security_group_id            = aws_security_group.nodes.id
  description                  = "All traffic between nodes"
  referenced_security_group_id = aws_security_group.nodes.id
  ip_protocol                  = "-1"
}

resource "aws_vpc_security_group_ingress_rule" "nodes_ssh" {
  for_each = toset(var.allowed_cidrs)

  security_group_id = aws_security_group.nodes.id
  description       = "SSH from allowed IPs (Ansible)"
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 22
  to_port           = 22
}

resource "aws_vpc_security_group_ingress_rule" "nodes_api_from_nlb" {
  security_group_id            = aws_security_group.nodes.id
  description                  = "Kubernetes API via the load balancer"
  referenced_security_group_id = aws_security_group.nlb.id
  ip_protocol                  = "tcp"
  from_port                    = 6443
  to_port                      = 6443
}

resource "aws_vpc_security_group_ingress_rule" "nodes_http_from_nlb" {
  security_group_id            = aws_security_group.nodes.id
  description                  = "Gateway HTTP NodePort via the load balancer"
  referenced_security_group_id = aws_security_group.nlb.id
  ip_protocol                  = "tcp"
  from_port                    = var.http_node_port
  to_port                      = var.http_node_port
}

resource "aws_vpc_security_group_ingress_rule" "nodes_https_from_nlb" {
  security_group_id            = aws_security_group.nodes.id
  description                  = "Gateway HTTPS NodePort via the load balancer"
  referenced_security_group_id = aws_security_group.nlb.id
  ip_protocol                  = "tcp"
  from_port                    = var.https_node_port
  to_port                      = var.https_node_port
}

resource "aws_vpc_security_group_egress_rule" "nodes_all" {
  security_group_id = aws_security_group.nodes.id
  description       = "Packages, container images, AWS APIs"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "-1"
}
