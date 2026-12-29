output "github_secrets" {
  description = "Secrets to add to this repository on GitHub. These IDs aren't passwords"
  value = {
    "repository" = {
      AZURE_CLIENT_ID       = module.github_actions_oidc.plan_client_id
      AZURE_SUBSCRIPTION_ID = data.azurerm_client_config.current.subscription_id
      AZURE_TENANT_ID       = data.azurerm_client_config.current.tenant_id
    }
    "environment ${var.environment}" = {
      AZURE_CLIENT_ID = module.github_actions_oidc.deploy_client_id
    }
  }
}
