locals {
  apim_name = coalesce(var.apim_name, "${var.project}-${var.environment}-apim")

  common_tags = {
    environment = var.environment
    project     = var.project
    owner       = var.owner
    managed_by  = "terraform"
    purpose     = "poc"
  }
}

resource "azurerm_resource_group" "this" {
  name     = "${var.project}-rg"
  location = var.location
  tags     = local.common_tags
}

module "networking" {
  source = "./modules/networking"

  project                    = var.project
  environment                = var.environment
  location                   = azurerm_resource_group.this.location
  resource_group_name        = azurerm_resource_group.this.name
  vnet_address_space         = var.vnet_address_space
  vm_subnet_address_prefixes = var.vm_subnet_address_prefixes
  allowed_ssh_cidr           = var.allowed_ssh_cidr
  allowed_api_cidr           = var.allowed_api_cidr
  api_port                   = var.api_port
  tags                       = local.common_tags
}

module "vm" {
  source = "./modules/vm"

  project              = var.project
  environment          = var.environment
  location             = azurerm_resource_group.this.location
  resource_group_name  = azurerm_resource_group.this.name
  subnet_id            = module.networking.vm_subnet_id
  vm_size              = var.vm_size
  admin_username       = var.admin_username
  admin_ssh_public_key = var.admin_ssh_public_key
  tags                 = local.common_tags
}

module "apim" {
  source = "./modules/apim"

  project                   = var.project
  environment               = var.environment
  location                  = azurerm_resource_group.this.location
  resource_group_name       = azurerm_resource_group.this.name
  apim_name                 = local.apim_name
  apim_sku_name             = var.apim_sku_name
  publisher_name            = var.apim_publisher_name
  publisher_email           = var.apim_publisher_email
  backend_service_url       = "http://${module.vm.public_ip_address}:${var.api_port}"
  api_path                  = var.api_path
  jwt_signing_key_base64    = var.jwt_signing_key_base64
  jwt_issuer                = var.jwt_issuer
  jwt_audience              = var.jwt_audience
  rate_limit_calls          = var.rate_limit_calls
  rate_limit_renewal_period = var.rate_limit_renewal_period
  tags                      = local.common_tags
}
