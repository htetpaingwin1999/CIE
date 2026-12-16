terraform {
  required_providers {
    aws = { source = "hashicorp/aws", configuration_aliases = [aws.singapore] }
  }
}
variable "prefix" { type = string }
variable "base" { type = number }
data "aws_region" "current" {}
variable "profile" { type = string }
variable "instance_type" { type = string }

variable "enable_ec2messages" { type = bool }

data "aws_caller_identity" "current" {}
data "aws_availability_zones" "local" {
  state = "available"
}

# Singapore owns S3. Other regions receive its network details.
variable "shared_s3" {
  type = object({
    hub               = object({ id = string, cidr = string, route_table_ids = list(string) })
    zone_id           = string
    endpoint_sg       = string
    different_account = bool
  })
  default = null
}

variable "ami_name_tag" {
  type    = string
  default = "hub-spoke-demo-ubuntu-no-ssm-agent"
}

data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["self"]

  filter {
    name   = "tag:Name"
    values = [var.ami_name_tag]
  }
}


locals {
  hub_cidr = "10.${var.base}.0.0/16"
  spokes = {
    for i in [1, 2] : "spoke${i}" => {
      cidr     = "10.${var.base + i}.0.0/16"
      subnet   = "10.${var.base + i}.1.0/24"
      az_index = i - 1
    }
  }
}

module "hub" {
  source = "../vpc"
  name   = "${var.prefix}-hub"
  cidr   = local.hub_cidr
  subnets = {
    for index in range(3) :
    data.aws_availability_zones.local.names[index] => cidrsubnet(local.hub_cidr, 8, index + 1)
  }
}

module "spoke" {
  source   = "../vpc"
  for_each = local.spokes
  name     = "${var.prefix}-${each.key}"
  cidr     = each.value.cidr
  subnets  = { (data.aws_availability_zones.local.names[each.value.az_index]) = each.value.subnet }
}

module "hub_peering" {
  source    = "../peering"
  providers = { aws.requester = aws, aws.accepter = aws }
  for_each  = local.spokes

  name                = "${var.prefix}-hub-to-${each.key}"
  different_account   = false
  different_region    = false
  accepter_account_id = data.aws_caller_identity.current.account_id
  accepter_region     = data.aws_region.current.region
  requester           = module.hub.network
  accepter            = module.spoke[each.key].network
}

module "hub_endpoints" {
  source = "../endpoints"

  name               = "${var.prefix}-hub"
  region             = data.aws_region.current.region
  vpc_id             = module.hub.network.id
  subnet_ids         = module.hub.network.subnet_ids
  client_cidrs       = { for key, spoke in local.spokes : key => spoke.cidr }
  host_s3            = var.shared_s3 == null
  consumer_vpcs      = { for key, spoke in module.spoke : key => spoke.network.id }
  enable_ec2messages = var.enable_ec2messages
}

module "shared_s3" {
  count     = var.shared_s3 == null ? 0 : 1
  source    = "../shared-s3"
  providers = { aws.hub = aws.singapore, aws.consumer = aws }

  hub                 = var.shared_s3.hub
  zone_id             = var.shared_s3.zone_id
  endpoint_sg         = var.shared_s3.endpoint_sg
  different_account   = var.shared_s3.different_account
  consumer_name       = var.prefix
  consumer_region     = data.aws_region.current.region
  consumer_account_id = data.aws_caller_identity.current.account_id
  spokes              = { for key, spoke in module.spoke : key => spoke.network }
}

resource "aws_iam_role" "ssm" {
  name = "${var.prefix}-spokes-ssm-${data.aws_region.current.region}"
  tags = { Name = "${var.prefix}-spokes-ssm" }
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.ssm.name
  policy_arn = "arn:aws:iam::aws:policy/AmazonSSMManagedInstanceCore"

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_iam_instance_profile" "ssm" {
  name = aws_iam_role.ssm.name
  role = aws_iam_role.ssm.name
  tags = { Name = "${var.prefix}-spokes-ssm" }

  lifecycle {
    create_before_destroy = true
  }
}

module "compute" {
  instance_profile = aws_iam_instance_profile.ssm.name
  source           = "../compute"
  for_each         = local.spokes

  name           = "${var.prefix}-${each.key}"
  region         = data.aws_region.current.region
  vpc_id         = module.spoke[each.key].network.id
  subnet_id      = module.spoke[each.key].network.subnet_ids[0]
  private_ip     = cidrhost(each.value.subnet, 10)
  endpoint_cidrs = merge({ local = local.hub_cidr }, var.shared_s3 == null ? {} : { singapore = var.shared_s3.hub.cidr })
  instance_type  = var.instance_type
  ami_id         = data.aws_ami.ubuntu.id

  depends_on = [module.hub_peering, module.hub_endpoints, module.shared_s3, aws_iam_role_policy_attachment.ssm]
}


output "custom_ami" { value = data.aws_ami.ubuntu.id }
output "hub" { value = module.hub.network }
output "account_id" { value = data.aws_caller_identity.current.account_id }
output "zone_id" { value = module.hub_endpoints.zone_id }
output "services" { value = module.hub_endpoints.services }
output "s3_security_group_id" { value = module.hub_endpoints.s3_security_group_id }

output "session_manager_commands" {
  value = {
    for key, instance in module.compute :
    "${var.prefix}-${key}" => "aws ssm start-session --target ${instance.instance_id} --profile ${var.profile} --region ${data.aws_region.current.region}"
  }
}
