variable "owner" {
  type        = string
  description = "Owner tag to which the artifact belongs"
  default     = "hub-spoke-demo"
}

variable "aws_region" {
  type        = string
  description = "AWS region to build the AMI in - must match the destination spokes"
  default     = "ap-southeast-1"
}

variable "aws_profile" {
  type        = string
  description = "AWS CLI shared credentials profile"
  default     = "free-master-user"
}

variable "aws_instance_type" {
  type        = string
  description = "Instance type used for the temporary build instance"
  default     = "t3.micro"
}
