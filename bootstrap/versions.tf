terraform {
  # A backend block can't use variables, so this is "sttfstate" plus the default name_suffix.
  backend "azurerm" {
    storage_account_name = "sttfstateprd1"
    container_name       = "bootstrap"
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
