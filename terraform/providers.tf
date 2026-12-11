terraform {
  required_version = ">= 1.15.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16"
    }
  }

  # For shared/non-sandbox deployments, bootstrap an Azure Storage Account with
  # blob versioning and soft-delete enabled, then uncomment and pass -backend-config:
  # backend "azurerm" {
  #   resource_group_name  = "apim-poc-tfstate-rg"
  #   storage_account_name = "apimpocstate001"
  #   container_name       = "tfstate"
  #   key                  = "dev/apim-rate-limiting.tfstate"
  # }
}

provider "azurerm" {
  subscription_id = var.subscription_id

  features {
    api_management {
      purge_soft_delete_on_destroy = true
      recover_soft_deleted         = false
    }
  }
}
