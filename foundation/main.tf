data "azurerm_client_config" "current" {}

data "azurerm_subscription" "current" {}

module "metadata" {
  source      = "git::https://github.com/tech4life-labs/azure-terraform-labels.git?ref=4dccfc9bfbc84d00efe9023facfc6edc9cf81046" # v0.0.9
  environment = var.environment
}
