output "api_endpoint" {
  description = "Use as kubeadm controlPlaneEndpoint (episode 3)."
  value       = "${aws_lb.this.dns_name}:6443"
}

output "apps_url" {
  description = "Apps through the Gateway (works from episode 4)."
  value       = "http://${aws_lb.this.dns_name}"
}

output "control_plane_nodes" {
  description = "Name, public IP and private IP of each control plane node."
  value = {
    for i in aws_instance.control_plane : i.tags["Name"] => {
      public_ip  = i.public_ip
      private_ip = i.private_ip
      zone       = i.availability_zone
    }
  }
}

output "worker_nodes" {
  description = "Name, public IP and private IP of each worker node."
  value = {
    for i in aws_instance.worker : i.tags["Name"] => {
      public_ip  = i.public_ip
      private_ip = i.private_ip
      zone       = i.availability_zone
    }
  }
}

output "ssh_example" {
  description = "Test SSH to the first control plane node."
  value       = "ssh ubuntu@${aws_instance.control_plane[0].public_ip}"
}
