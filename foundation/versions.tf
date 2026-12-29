terraform {
  # Lives in the storage account created below. The very first run uses local state instead, see README.md.
  backend "azurerm" {
    storage_account_name = "sttfstateprd1"
    container_name       = "foundation"
    key                  = "terraform.tfstate"
    use_azuread_auth     = true
  }

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 5.16.0"
    }
    azuread = {
      source  = "hashicorp/azuread"
      version = "~> 3.10.0"
    }
  }

  required_version = ">= 1.17.0"
}
