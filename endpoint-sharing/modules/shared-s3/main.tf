terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.hub, aws.consumer]
    }
  }
}

variable "hub" {
  type = object({ id = string, cidr = string, route_table_ids = list(string) })
}
variable "zone_id" { type = string }
variable "endpoint_sg" { type = string }

variable "consumer_name" { type = string }
variable "consumer_region" { type = string }
variable "consumer_account_id" { type = string }
variable "different_account" { type = bool }
variable "spokes" {
  type = map(object({ id = string, cidr = string, route_table_ids = list(string) }))
}


module "cross_region" {
  source              = "../peering"
  providers           = { aws.requester = aws.hub, aws.accepter = aws.consumer }
  for_each            = var.spokes
  name                = "sg-hub-to-${var.consumer_name}-${each.key}"
  different_account   = var.different_account
  different_region    = true
  accepter_account_id = var.consumer_account_id
  accepter_region     = var.consumer_region
  requester           = var.hub
  accepter            = each.value
}

resource "aws_route53_vpc_association_authorization" "singapore_s3" {
  provider   = aws.hub
  for_each   = var.different_account ? var.spokes : {}
  zone_id    = var.zone_id
  vpc_id     = each.value.id
  vpc_region = var.consumer_region
}

resource "aws_route53_zone_association" "singapore_s3" {
  depends_on = [aws_route53_vpc_association_authorization.singapore_s3]
  provider   = aws.consumer
  for_each   = var.spokes
  zone_id    = var.zone_id
  vpc_id     = each.value.id
  vpc_region = var.consumer_region
}

resource "aws_vpc_security_group_ingress_rule" "from_consumer" {
  provider          = aws.hub
  for_each          = var.spokes
  security_group_id = var.endpoint_sg
  cidr_ipv4         = each.value.cidr
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

