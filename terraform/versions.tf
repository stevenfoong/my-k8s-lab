terraform {
  required_version = ">= 1.6"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  region = var.region

  # Every resource gets these tags, so it is easy to find (and clean up) the lab.
  default_tags {
    tags = {
      Project = var.cluster_name
      Owner   = "k8s-aws-lab"
    }
  }
}
