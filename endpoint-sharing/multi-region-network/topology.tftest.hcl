variables {
  ireland_profile = "mock-ireland"
}

mock_provider "aws" {
  alias = "singapore"
  mock_data "aws_region" {
    defaults = { region = "ap-southeast-1" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111111111111" }
  }
  mock_data "aws_availability_zones" {
    defaults = { names = ["test-a", "test-b", "test-c"] }
  }
}

mock_provider "aws" {
  alias = "tokyo"
  mock_data "aws_region" {
    defaults = { region = "ap-northeast-1" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "111111111111" }
  }
  mock_data "aws_availability_zones" {
    defaults = { names = ["test-a", "test-b", "test-c"] }
  }
}

mock_provider "aws" {
  alias = "ireland"
  mock_data "aws_region" {
    defaults = { region = "eu-west-1" }
  }
  mock_data "aws_caller_identity" {
    defaults = { account_id = "222222222222" }
  }
  mock_data "aws_availability_zones" {
    defaults = { names = ["test-a", "test-b", "test-c"] }
  }
}

run "three_regions" {
  assert {
    condition = alltrue([
      for hub in [module.singapore.hub, module.tokyo.hub, module.ireland.hub] :
      length(hub.subnet_ids) == 3 && length(hub.route_table_ids) == 3
    ])
    error_message = "Each hub must have three private subnets and three route tables."
  }
  assert {
    condition     = length(output.private_zone_ids) == 3 && contains(module.singapore.services, "s3") && !contains(module.tokyo.services, "s3") && !contains(module.ireland.services, "s3")
    error_message = "Expected three private zones and S3 only in Singapore."
  }
  command = plan
  assert {
    condition     = length(output.session_manager_commands) == 6 && length(output.endpoint_vpc_ids) == 3 && length(output.custom_amis) == 3
    error_message = "Expected three hubs, six instances and three regional AMIs."
  }
}

run "reject_same_account_ireland" {
  command = plan
  providers = {
    aws.singapore = aws.singapore
    aws.tokyo     = aws.tokyo
    aws.ireland   = aws.tokyo
  }
  expect_failures = [output.account_ids]
}
