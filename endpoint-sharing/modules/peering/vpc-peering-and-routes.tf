terraform {
  required_providers {
    aws = {
      source                = "hashicorp/aws"
      configuration_aliases = [aws.requester, aws.accepter]
    }
  }
}

variable "name" { type = string }
variable "different_account" { type = bool }
variable "different_region" { type = bool }
variable "accepter_account_id" { type = string }
variable "accepter_region" { type = string }
variable "requester" {
  type = object({
    id              = string,
    cidr            = string,
    route_table_ids = list(string)
  })
}
variable "accepter" {
  type = object({
    id              = string,
    cidr            = string,
    route_table_ids = list(string)
  })
}

resource "aws_vpc_peering_connection" "link" {
  provider      = aws.requester
  vpc_id        = var.requester.id
  peer_vpc_id   = var.accepter.id
  peer_owner_id = var.different_account ? var.accepter_account_id : null
  peer_region   = var.different_region ? var.accepter_region : null
  auto_accept   = !var.different_account && !var.different_region
  tags          = { Name = var.name }
}

resource "aws_vpc_peering_connection_accepter" "link" {
  provider = aws.accepter
  # Create only for cross-account or cross-region peering.
  count                     = var.different_account || var.different_region ? 1 : 0
  vpc_peering_connection_id = aws_vpc_peering_connection.link.id
  auto_accept               = true
}

resource "aws_route" "requester" {
  provider                  = aws.requester
  count                     = length(var.requester.route_table_ids)
  route_table_id            = var.requester.route_table_ids[count.index]
  destination_cidr_block    = var.accepter.cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.link.id
  depends_on                = [aws_vpc_peering_connection_accepter.link]
}

resource "aws_route" "accepter" {
  provider                  = aws.accepter
  count                     = length(var.accepter.route_table_ids)
  route_table_id            = var.accepter.route_table_ids[count.index]
  destination_cidr_block    = var.requester.cidr
  vpc_peering_connection_id = aws_vpc_peering_connection.link.id
  depends_on                = [aws_vpc_peering_connection_accepter.link]
}
