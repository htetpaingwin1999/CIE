terraform {
  required_version = ">= 1.9"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

provider "aws" {
  alias   = "singapore"
  region  = "ap-southeast-1"
  profile = var.hub_profile
}

provider "aws" {
  alias   = "tokyo"
  region  = "ap-northeast-1"
  profile = var.hub_profile
}

provider "aws" {
  alias   = "ireland"
  region  = "eu-west-1"
  profile = var.ireland_profile
}

