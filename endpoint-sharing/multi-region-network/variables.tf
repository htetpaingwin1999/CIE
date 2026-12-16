variable "hub_profile" {
  type    = string
  default = "free-master-user"
}

variable "ireland_profile" {
  description = "AWS profile for the separate Ireland account."
  type        = string
}

variable "instance_type" {
  type    = string
  default = "t3.micro"
}

variable "enable_ec2messages" {
  type    = bool
  default = true
}
