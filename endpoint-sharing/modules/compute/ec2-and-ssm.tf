terraform {
  required_providers {
    aws = { source = "hashicorp/aws" }
  }
}

variable "name" { type = string }
variable "region" { type = string }
variable "vpc_id" { type = string }
variable "subnet_id" { type = string }
variable "private_ip" {
  type    = string
  default = null
}
variable "endpoint_cidrs" { type = map(string) }
variable "instance_type" { type = string }
variable "ami_id" { type = string }
variable "instance_profile" { type = string }

resource "aws_security_group" "instance" {
  name   = "${var.name}-ec2-sg"
  vpc_id = var.vpc_id
  tags   = { Name = "${var.name}-ec2-sg" }

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_egress_rule" "https" {
  for_each          = var.endpoint_cidrs
  security_group_id = aws_security_group.instance.id
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_instance" "this" {
  private_ip                  = var.private_ip
  ami                         = var.ami_id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  associate_public_ip_address = false
  iam_instance_profile        = var.instance_profile
  vpc_security_group_ids      = [aws_security_group.instance.id]
  user_data                   = templatefile("${path.module}/templates/install-ssm-agent.sh", { region = var.region, instance = var.name })
  user_data_replace_on_change = true
  tags                        = { Name = "${var.name}-ec2" }
  depends_on                  = [aws_vpc_security_group_egress_rule.https]
}

resource "aws_ec2_tag" "instance_eni_name" {
  resource_id = aws_instance.this.primary_network_interface_id
  key         = "Name"
  value       = "${var.name}-ec2-eni"
}

output "instance_id" {
  value = aws_instance.this.id
}
