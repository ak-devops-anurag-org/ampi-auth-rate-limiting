# networking

Provisions the Virtual Network, VM subnet, Network Security Group (inbound TCP 22 for SSH and TCP 3000 for the Node.js API, with configurable CIDR/service-tag filters), and subnet-level NSG association.

## Usage

```hcl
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
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| project | Project/system name | string | n/a | yes |
| environment | Deployment environment (`dev`, `staging`, `prod`) | string | n/a | yes |
| location | Azure region | string | n/a | yes |
| resource_group_name | Existing Resource Group name | string | n/a | yes |
| vnet_address_space | Virtual Network CIDR block(s) | list(string) | n/a | yes |
| vm_subnet_name | Optional custom VM subnet name | string | `null` | no |
| vm_subnet_address_prefixes | VM subnet CIDR block(s) | list(string) | n/a | yes |
| allowed_ssh_cidr | Source CIDR/service tag for SSH | string | `"0.0.0.0/0"` | no |
| allowed_api_cidr | Source CIDR/service tag for Node API port | string | `"0.0.0.0/0"` | no |
| api_port | Backend Node.js API TCP port | number | `3000` | no |
| tags | Resource tags | map(string) | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| vnet_id | Resource ID of the Virtual Network |
| vnet_name | Name of the Virtual Network |
| vm_subnet_id | Resource ID of the VM subnet |
| vm_nsg_id | Resource ID of the VM Network Security Group |
