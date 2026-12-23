# Latest Ubuntu 24.04 LTS image from Canonical.
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_key_pair" "lab" {
  key_name   = "${var.cluster_name}-key"
  public_key = var.ssh_public_key
}

resource "aws_instance" "control_plane" {
  count = var.control_plane_count

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.control_plane_instance_type
  key_name               = aws_key_pair.lab.key_name
  iam_instance_profile   = aws_iam_instance_profile.node.name
  vpc_security_group_ids = [aws_security_group.nodes.id]

  # Spread across the three zones: cp-1 in zone a, cp-2 in zone b, cp-3 in zone c.
  subnet_id = aws_subnet.public[count.index % length(aws_subnet.public)].id

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size
    encrypted   = true

    # Tag the disk too, so it is easy to recognise in the EC2 Volumes list.
    tags = {
      Name    = "${var.cluster_name}-cp-${count.index + 1}-root"
      Project = var.cluster_name
      Cluster = var.cluster_name
    }
  }

  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required" # IMDSv2 only
    # Pods are one network hop further than the node. Without 2 here,
    # the EBS CSI driver cannot read instance metadata (episode 5).
    http_put_response_hop_limit = 2
  }

  tags = {
    Name    = "${var.cluster_name}-cp-${count.index + 1}"
    Role    = "control-plane"
    Cluster = var.cluster_name
  }
}

resource "aws_instance" "worker" {
  count = var.worker_count

  ami                    = data.aws_ami.ubuntu.id
  instance_type          = var.worker_instance_type
  key_name               = aws_key_pair.lab.key_name
  iam_instance_profile   = aws_iam_instance_profile.node.name
  vpc_security_group_ids = [aws_security_group.nodes.id]

  subnet_id = aws_subnet.public[count.index % length(aws_subnet.public)].id

  root_block_device {
    volume_type = "gp3"
    volume_size = var.root_volume_size
    encrypted   = true

    tags = {
      Name    = "${var.cluster_name}-worker-${count.index + 1}-root"
      Project = var.cluster_name
      Cluster = var.cluster_name
    }
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  tags = {
    Name    = "${var.cluster_name}-worker-${count.index + 1}"
    Role    = "worker"
    Cluster = var.cluster_name
  }
}
