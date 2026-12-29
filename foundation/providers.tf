provider "azurerm" {
  # Azure only lets you use a type of service after it has been registered, once per subscription
  resource_providers_to_register = [
    "Microsoft.Storage",
    "Microsoft.ContainerRegistry",
  ]

  storage_use_azuread = true

  features {}
}

provider "azuread" {}
