################################################################################
# Required plugins - the amazon-ebs builder is a separate plugin since
# Packer 1.7+ and must be declared explicitly, then fetched with
# `packer init .` (see README.md). The GitLab reference repo this was
# adapted from omits this block and relies on a pre-populated local plugin
# cache; it's added here so `packer init && packer build` works standalone.
################################################################################

packer {
  required_plugins {
    amazon = {
      version = ">= 1.3.0"
      source   = "github.com/hashicorp/amazon"
    }
  }
}

################################################################################
# Ubuntu 24.04 AMI with the pre-installed SSM Agent snap removed, so the
# resulting image needs SSM Agent installed manually via user_data at
# instance launch - this is what exercises the S3 interface endpoint
# (../04-endpoints): the agent package is downloaded from the
# "amazon-ssm-<region>" public S3 bucket over the Hub's private S3 DNS
# instead of needing an Internet Gateway/NAT.
################################################################################

source "amazon-ebs" "no_ssm_agent" {
  ami_name      = "${var.owner}-ubuntu-no-ssm-agent-{{timestamp}}"
  region        = var.aws_region
  profile       = var.aws_profile
  instance_type = var.aws_instance_type
  # ami_groups = ["all"] # makes the AMI public - leave commented out

  tags = {
    Name = "${var.owner}-ubuntu-no-ssm-agent"
  }

  source_ami_filter {
    filters = {
      virtualization-type = "hvm"
      name                = "ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"
      root-device-type    = "ebs"
    }
    owners      = ["099720109477"] # Canonical
    most_recent = true
  }

  communicator = "ssh"
  ssh_username = "ubuntu"
}

build {
  sources = [
    "source.amazon-ebs.no_ssm_agent"
  ]

  provisioner "shell" {
    inline = [
      "sleep 10",
      "sudo snap remove amazon-ssm-agent"
    ]
  }
}
