provider "azurerm" {
  features {
    resource_group {
      # Prototypes: removing a project deletes its resource group and everything still in it.
      prevent_deletion_if_contains_resources = false
    }
  }
}

provider "azuread" {}
