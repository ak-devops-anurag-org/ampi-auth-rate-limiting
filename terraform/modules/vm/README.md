# vm

Provisions a cost-optimized Ubuntu 24.04 LTS Linux Virtual Machine with a Static Standard Public IP, NIC attached to an existing subnet, and cloud-init bootstrap (Docker, Docker Compose plugin, Node.js 22 LTS, npm, git, curl).

## Usage

```hcl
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
```

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|----------|
| project | Project/system name | string | n/a | yes |
| environment | Deployment environment (`dev`, `staging`, `prod`) | string | n/a | yes |
| location | Azure region | string | n/a | yes |
| resource_group_name | Existing Resource Group name | string | n/a | yes |
| subnet_id | Existing Subnet ID for the VM NIC | string | n/a | yes |
| vm_size | Azure VM size | string | `"Standard_B2ts_v2"` | no |
| admin_username | Admin SSH username | string | `"azureuser"` | no |
| admin_ssh_public_key | Admin SSH public key | string | n/a | yes |
| tags | Resource tags | map(string) | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| vm_id | Resource ID of the Linux Virtual Machine |
| public_ip_address | Static Public IP address assigned to the Linux VM |
| private_ip_address | Private IP address assigned to the Linux VM NIC |
