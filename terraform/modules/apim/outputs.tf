output "apim_id" {
  description = "Resource ID of the Azure API Management service."
  value       = azurerm_api_management.this.id
}

output "apim_name" {
  description = "Name of the Azure API Management service."
  value       = azurerm_api_management.this.name
}

output "gateway_url" {
  description = "Public Gateway URL of the Azure API Management service."
  value       = azurerm_api_management.this.gateway_url
}

output "api_base_url" {
  description = "Full base URL for invoking the configured Orders & Analytics API through APIM."
  value       = var.api_path != "" ? "${azurerm_api_management.this.gateway_url}/${trim(var.api_path, "/")}" : azurerm_api_management.this.gateway_url
}
