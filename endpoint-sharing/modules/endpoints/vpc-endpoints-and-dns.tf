terraform {
  required_providers {
    aws = {
      source = "hashicorp/aws"
    }
  }
}

variable "name" { type = string }
variable "region" { type = string }
variable "vpc_id" { type = string }
variable "subnet_ids" { type = list(string) }
variable "client_cidrs" { type = map(string) }
variable "consumer_vpcs" { type = map(string) }
variable "enable_ec2messages" { type = bool }
variable "host_s3" { type = bool }

locals {
  services = toset(concat(
    ["ssm", "ssmmessages"],
    var.enable_ec2messages ? ["ec2messages"] : [],
    var.host_s3 ? ["s3"] : []
  ))
  endpoint_enis = {
    for pair in setproduct(local.services, range(length(var.subnet_ids))) :
    "${pair[0]}-${pair[1]}" => { service = pair[0], subnet_id = var.subnet_ids[pair[1]] }
  }
}

resource "aws_security_group" "endpoint" {
  name   = "${var.name}-endpoints-sg"
  tags   = { Name = "${var.name}-endpoints-sg" }
  vpc_id = var.vpc_id

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "https" {
  for_each          = var.client_cidrs
  security_group_id = aws_security_group.endpoint.id
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_endpoint" "service" {
  for_each            = local.services
  vpc_id              = var.vpc_id
  service_name        = "com.amazonaws.${var.region}.${each.key}"
  vpc_endpoint_type   = "Interface"
  subnet_ids          = var.subnet_ids
  security_group_ids  = each.key == "s3" ? [aws_security_group.s3[0].id] : [aws_security_group.endpoint.id]
  private_dns_enabled = false

  tags = { Name = "${var.name}-${each.key}-endpoint" }

  depends_on = [aws_vpc_security_group_ingress_rule.https]
}

data "aws_network_interface" "endpoint" {
  for_each = local.endpoint_enis

  filter {
    name   = "network-interface-id"
    values = aws_vpc_endpoint.service[each.value.service].network_interface_ids
  }

  filter {
    name   = "subnet-id"
    values = [each.value.subnet_id]
  }
}

# AWS creates the endpoint ENIs without copying the endpoint's Name tag.
# Tag each ENI with its service and Availability Zone after creation.
# Example Name for ssm-0 in ap-southeast-1a: singapore-hub-ssm-endpoint-eni-ap-southeast-1a
resource "aws_ec2_tag" "endpoint_eni_name" {
  for_each = data.aws_network_interface.endpoint

  resource_id = each.value.id
  key         = "Name"
  value       = "${var.name}-${local.endpoint_enis[each.key].service}-endpoint-eni-${each.value.availability_zone}"
}

# Remote spokes need access only to S3.
resource "aws_security_group" "s3" {
  count  = var.host_s3 ? 1 : 0
  name   = "${var.name}-s3-sg"
  vpc_id = var.vpc_id
  tags   = { Name = "${var.name}-s3-sg" }
}

resource "aws_vpc_security_group_ingress_rule" "local_s3" {
  for_each = var.host_s3 ? var.client_cidrs : {}
  # The S3 security group uses count, so [0] selects its only instance when host_s3 is true.
  security_group_id = aws_security_group.s3[0].id
  cidr_ipv4         = each.value
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_route53_zone" "regional" {
  name = "${var.region}.amazonaws.com"
  vpc {
    vpc_id     = var.vpc_id
    vpc_region = var.region
  }
  # Spoke associations are managed separately.
  lifecycle {
    ignore_changes = [vpc]
  }
}

resource "aws_route53_zone_association" "spoke" {
  for_each   = var.consumer_vpcs
  zone_id    = aws_route53_zone.regional.zone_id
  vpc_id     = each.value
  vpc_region = var.region
}

locals {
  # Map each service name to its endpoint DNS target.
  service_dns_targets = {
    for service in local.services : service => aws_vpc_endpoint.service[service].dns_entry[0]
  }

  # Both s3 and bucket names such as my-bucket.s3 use the same S3 endpoint.
  s3_bucket_dns_target = var.host_s3 ? { "*.s3" = local.service_dns_targets["s3"] } : {}
}

resource "aws_route53_record" "service" {
  for_each = merge(local.service_dns_targets, local.s3_bucket_dns_target)

  # Create the record in our private hosted zone.
  zone_id = aws_route53_zone.regional.zone_id
  name    = "${each.key}.${aws_route53_zone.regional.name}"
  type    = "A" # Return IPv4 addresses.

  # Point the alias to the endpoint using its AWS-provided DNS name and zone ID.
  alias {
    name                   = each.value.dns_name
    zone_id                = each.value.hosted_zone_id
    evaluate_target_health = false
  }
}

output "zone_id" { value = aws_route53_zone.regional.id }
output "services" { value = local.services }
output "s3_security_group_id" { value = one(aws_security_group.s3[*].id) }

moved {
  from = aws_route53_zone.regional[0]
  to   = aws_route53_zone.regional
}
