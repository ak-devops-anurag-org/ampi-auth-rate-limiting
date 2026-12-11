output "resource_group_name" {
  description = "Name of the Azure Resource Group containing the PoC resources."
  value       = azurerm_resource_group.this.name
}

output "apim_gateway_url" {
  description = "Azure API Management Gateway URL."
  value       = module.apim.gateway_url
}

output "apim_api_base_url" {
  description = "Base URL of the Orders & Analytics API exposed via APIM."
  value       = module.apim.api_base_url
}

output "vm_public_ip" {
  description = "Static Public IP address of the Linux VM hosting the Node.js API."
  value       = module.vm.public_ip_address
}

output "vm_backend_url" {
  description = "Direct backend HTTP URL configured on APIM."
  value       = "http://${module.vm.public_ip_address}:${var.api_port}"
}

output "ssh_command" {
  description = "Ready-to-run SSH command for connecting to the Linux VM."
  value       = "ssh ${var.admin_username}@${module.vm.public_ip_address}"
}
