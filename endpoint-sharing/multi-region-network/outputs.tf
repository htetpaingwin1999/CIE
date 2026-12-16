output "account_ids" {
  value = {
    singapore = module.singapore.account_id
    tokyo     = module.tokyo.account_id
    ireland   = module.ireland.account_id
  }

  precondition {
    condition     = module.singapore.account_id == module.tokyo.account_id && module.ireland.account_id != module.singapore.account_id
    error_message = "Singapore and Tokyo must share an account. Ireland must use a separate account."
  }
}

output "endpoint_vpc_ids" {
  value = {
    singapore = module.singapore.hub.id
    tokyo     = module.tokyo.hub.id
    ireland   = module.ireland.hub.id
  }
}

output "custom_amis" {
  value = {
    singapore = module.singapore.custom_ami
    tokyo     = module.tokyo.custom_ami
    ireland   = module.ireland.custom_ami
  }
}

output "session_manager_commands" {
  value = merge(
    module.singapore.session_manager_commands,
    module.tokyo.session_manager_commands,
    module.ireland.session_manager_commands,
  )
}

output "private_zone_ids" {
  value = {
    singapore = module.singapore.zone_id
    tokyo     = module.tokyo.zone_id
    ireland   = module.ireland.zone_id
  }
}
