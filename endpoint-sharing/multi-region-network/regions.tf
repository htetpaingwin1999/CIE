module "singapore" {
  source = "../modules/regional"
  providers = {
    // child_module_provider = parent_module_provider
    // Default provider for local regional resources (VPC, subnets, EC2, etc.)
    aws = aws.singapore,
    // Singapore provider for shared S3 endpoint-related resources
    aws.singapore = aws.singapore
  }

  prefix             = "singapore"
  base               = 10
  profile            = var.hub_profile
  instance_type      = var.instance_type
  enable_ec2messages = var.enable_ec2messages
}

module "tokyo" {
  ami_name_tag = "htetpaingwin-ubuntu-no-ssm-agent"
  source       = "../modules/regional"
  providers = {
    // child_module_provider = parent_module_provider
    // Default provider for local regional resources (VPC, subnets, EC2, etc.)
    aws = aws.tokyo,
    // Singapore provider for shared S3 endpoint-related resources
    aws.singapore = aws.singapore
  }

  shared_s3 = {
    hub               = module.singapore.hub
    zone_id           = module.singapore.zone_id
    endpoint_sg       = module.singapore.s3_security_group_id
    different_account = false
  }

  prefix             = "jp"
  base               = 20
  profile            = var.hub_profile
  instance_type      = var.instance_type
  enable_ec2messages = var.enable_ec2messages
}

module "ireland" {
  source = "../modules/regional"
  providers = {
    // child_module_provider = parent_module_provider
    // Default provider for local regional resources (VPC, subnets, EC2, etc.)
    aws = aws.ireland,
    // Singapore provider for shared S3 endpoint-related resources
    aws.singapore = aws.singapore
  }

  shared_s3 = {
    hub               = module.singapore.hub
    zone_id           = module.singapore.zone_id
    endpoint_sg       = module.singapore.s3_security_group_id
    different_account = true
  }

  prefix             = "ireland"
  base               = 30
  profile            = var.ireland_profile
  instance_type      = var.instance_type
  enable_ec2messages = var.enable_ec2messages
}


moved {
  from = module.tokyo[0]
  to   = module.tokyo
}

moved {
  from = module.ireland[0]
  to   = module.ireland
}
