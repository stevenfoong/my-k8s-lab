# One Network Load Balancer in front of the cluster:
#   6443     -> control plane nodes (Kubernetes API, kubectl, joining nodes)
#   80 / 443 -> worker NodePorts (the Gateway, from episode 4)

resource "aws_lb" "this" {
  name               = "${var.cluster_name}-nlb"
  load_balancer_type = "network"
  internal           = false
  subnets            = aws_subnet.public[*].id
  security_groups    = [aws_security_group.nlb.id]

  enable_cross_zone_load_balancing = true
}

# ---------- Kubernetes API ----------

resource "aws_lb_target_group" "api" {
  name     = "${var.cluster_name}-api"
  port     = 6443
  protocol = "TCP"
  vpc_id   = aws_vpc.this.id

  # Important: a control plane node talks to the API through this load balancer.
  # With client IP preservation on, a request that lands back on the same node
  # (hairpin) is dropped, and kubeadm join fails at random. Turn it off.
  preserve_client_ip = false

  health_check {
    protocol = "TCP"
    port     = "traffic-port"
  }
}

resource "aws_lb_target_group_attachment" "api" {
  count = var.control_plane_count

  target_group_arn = aws_lb_target_group.api.arn
  target_id        = aws_instance.control_plane[count.index].id
  port             = 6443
}

resource "aws_lb_listener" "api" {
  load_balancer_arn = aws_lb.this.arn
  port              = 6443
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.api.arn
  }
}

# ---------- Apps (HTTP and HTTPS) ----------
# These targets stay unhealthy until the Gateway exists in episode 4. That is expected.

resource "aws_lb_target_group" "http" {
  name     = "${var.cluster_name}-http"
  port     = var.http_node_port
  protocol = "TCP"
  vpc_id   = aws_vpc.this.id

  # Same as the API: traffic arrives from the load balancer's own address,
  # so the node security group can simply allow "from the load balancer".
  # (Lab trade-off: apps see the load balancer's IP, not the visitor's.)
  preserve_client_ip = false

  health_check {
    protocol = "TCP"
    port     = "traffic-port"
  }
}

resource "aws_lb_target_group_attachment" "http" {
  count = var.worker_count

  target_group_arn = aws_lb_target_group.http.arn
  target_id        = aws_instance.worker[count.index].id
  port             = var.http_node_port
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.http.arn
  }
}

resource "aws_lb_target_group" "https" {
  name     = "${var.cluster_name}-https"
  port     = var.https_node_port
  protocol = "TCP"
  vpc_id   = aws_vpc.this.id

  # Same as the API: traffic arrives from the load balancer's own address,
  # so the node security group can simply allow "from the load balancer".
  # (Lab trade-off: apps see the load balancer's IP, not the visitor's.)
  preserve_client_ip = false

  health_check {
    protocol = "TCP"
    port     = "traffic-port"
  }
}

resource "aws_lb_target_group_attachment" "https" {
  count = var.worker_count

  target_group_arn = aws_lb_target_group.https.arn
  target_id        = aws_instance.worker[count.index].id
  port             = var.https_node_port
}

resource "aws_lb_listener" "https" {
  load_balancer_arn = aws_lb.this.arn
  port              = 443
  protocol          = "TCP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.https.arn
  }
}
