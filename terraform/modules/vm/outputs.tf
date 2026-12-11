output "vm_id" {
  description = "Resource ID of the Linux Virtual Machine."
  value       = azurerm_linux_virtual_machine.this.id
}

output "public_ip_address" {
  description = "Static Public IP address assigned to the Linux VM."
  value       = azurerm_public_ip.this.ip_address
}

output "private_ip_address" {
  description = "Private IP address assigned to the Linux VM NIC."
  value       = azurerm_network_interface.this.private_ip_address
}
