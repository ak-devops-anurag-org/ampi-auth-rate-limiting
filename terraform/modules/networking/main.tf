locals {
  name_prefix    = "${var.project}-${var.environment}"
  vm_subnet_name = coalesce(var.vm_subnet_name, "${local.name_prefix}-vm-snet")

  nsg_rules = {
    ssh = {
      name                  = "AllowInboundSSH"
      priority              = 100
      destination_port      = "22"
      source_address_prefix = var.allowed_ssh_cidr
      description           = "Allow inbound SSH administration access."
    }
    node_api = {
      name                  = "AllowInboundNodeAPI"
      priority              = 110
      destination_port      = tostring(var.api_port)
      source_address_prefix = var.allowed_api_cidr
      description           = "Allow inbound HTTP traffic to the Node.js backend API."
    }
  }
}

resource "azurerm_virtual_network" "this" {
  name                = "${local.name_prefix}-vnet"
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = var.vnet_address_space
  tags                = var.tags
}

resource "azurerm_subnet" "vm" {
  name                 = local.vm_subnet_name
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = var.vm_subnet_address_prefixes
}

resource "azurerm_network_security_group" "vm" {
  name                = "${local.name_prefix}-vm-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  dynamic "security_rule" {
    for_each = local.nsg_rules
    content {
      name                       = security_rule.value.name
      priority                   = security_rule.value.priority
      direction                  = "Inbound"
      access                     = "Allow"
      protocol                   = "Tcp"
      source_port_range          = "*"
      destination_port_range     = security_rule.value.destination_port
      source_address_prefix      = security_rule.value.source_address_prefix
      destination_address_prefix = "*"
      description                = security_rule.value.description
    }
  }
}

resource "azurerm_subnet_network_security_group_association" "vm" {
  subnet_id                 = azurerm_subnet.vm.id
  network_security_group_id = azurerm_network_security_group.vm.id
}
