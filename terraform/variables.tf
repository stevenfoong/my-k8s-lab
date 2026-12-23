variable "region" {
  description = "AWS region. ap-southeast-5 is Asia Pacific (Malaysia)."
  type        = string
  default     = "ap-southeast-5"
}

variable "cluster_name" {
  description = "Name used for tags and resource names."
  type        = string
  default     = "k8s-lab"
}

variable "allowed_cidrs" {
  description = "Public IPs allowed to reach SSH, the Kubernetes API and the apps, each as a /32. For example your Linux box and your laptop."
  type        = list(string)

  validation {
    condition     = length(var.allowed_cidrs) > 0 && alltrue([for c in var.allowed_cidrs : can(cidrhost(c, 0)) && endswith(c, "/32")])
    error_message = "Give at least one address, each with /32, for example [\"203.0.113.10/32\"]."
  }
}

variable "ssh_public_key" {
  description = "Contents of your SSH public key (e.g. ~/.ssh/id_ed25519.pub)."
  type        = string
}

variable "vpc_cidr" {
  description = "Address range for the lab VPC."
  type        = string
  default     = "10.20.0.0/16"
}

variable "control_plane_count" {
  description = "Number of control plane nodes. Use an odd number (3) so etcd keeps a majority."
  type        = number
  default     = 3
}

variable "worker_count" {
  description = "Number of worker nodes."
  type        = number
  default     = 3
}

variable "control_plane_instance_type" {
  description = "Instance type for control plane nodes (kubeadm needs at least 2 vCPU and 2 GB)."
  type        = string
  default     = "t3.medium"
}

variable "worker_instance_type" {
  description = "Instance type for worker nodes. Use t3.large if monitoring feels slow."
  type        = string
  default     = "t3.medium"
}

variable "root_volume_size" {
  description = "Root disk size in GB for every node."
  type        = number
  default     = 30
}

variable "http_node_port" {
  description = "NodePort the Gateway will use for HTTP (load balancer port 80 forwards here)."
  type        = number
  default     = 30080
}

variable "https_node_port" {
  description = "NodePort the Gateway will use for HTTPS (load balancer port 443 forwards here)."
  type        = number
  default     = 30443
}
