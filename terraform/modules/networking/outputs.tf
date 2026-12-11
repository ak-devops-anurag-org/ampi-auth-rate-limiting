output "vnet_id" {
  description = "Resource ID of the Virtual Network."
  value       = azurerm_virtual_network.this.id
}

output "vnet_name" {
  description = "Name of the Virtual Network."
  value       = azurerm_virtual_network.this.name
}

output "vm_subnet_id" {
  description = "Resource ID of the VM subnet."
  value       = azurerm_subnet.vm.id
}

output "vm_nsg_id" {
  description = "Resource ID of the Network Security Group associated with the VM subnet."
  value       = azurerm_network_security_group.vm.id
}
