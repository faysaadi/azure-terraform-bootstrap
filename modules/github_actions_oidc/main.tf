locals {
  subject_prefix = "repo:${var.repository.owner}@${var.repository.owner_id}/${var.repository.name}@${var.repository.id}"
}

# Plan identity: reads resources and state, changes nothing. Only usable from pull requests.
resource "azuread_application_registration" "plan" {
  display_name = "appreg-gha-${var.name}-${var.environment}-plan"
}

resource "azuread_service_principal" "plan" {
  client_id   = azuread_application_registration.plan.client_id
  description = "GitHub Actions plan identity for ${var.name} in ${var.environment}"
}

resource "azuread_application_federated_identity_credential" "plan" {
  #checkov:skip=CKV_AZURE_249:False alarm: Checkov doesn't understand the @ in GitHub's subjects

  application_id = azuread_application_registration.plan.id
  display_name   = "fid-${var.name}-${var.environment}-plan"
  audiences      = ["api://AzureADTokenExchange"]
  issuer         = "https://token.actions.githubusercontent.com"
  subject        = "${local.subject_prefix}:pull_request"
}

resource "azurerm_role_assignment" "plan_reader" {
  scope                = var.scope_id
  role_definition_name = "Reader"
  principal_id         = azuread_service_principal.plan.object_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "plan_state" {
  scope                = var.state_container_id
  role_definition_name = "Storage Blob Data Reader"
  principal_id         = azuread_service_principal.plan.object_id
  principal_type       = "ServicePrincipal"
}

# Deploy identity: only usable from the "<environment>" GitHub environment, which must be limited to main.
resource "azuread_application_registration" "deploy" {
  display_name = "appreg-gha-${var.name}-${var.environment}-deploy"
}

resource "azuread_service_principal" "deploy" {
  client_id   = azuread_application_registration.deploy.client_id
  description = "GitHub Actions deploy identity for ${var.name} in ${var.environment}"
}

resource "azuread_application_federated_identity_credential" "deploy" {
  #checkov:skip=CKV_AZURE_249:False alarm: Checkov doesn't understand the @ in GitHub's subjects

  application_id = azuread_application_registration.deploy.id
  display_name   = "fid-${var.name}-${var.environment}-deploy"
  audiences      = ["api://AzureADTokenExchange"]
  issuer         = "https://token.actions.githubusercontent.com"
  subject        = "${local.subject_prefix}:environment:${var.environment}"
}

resource "azurerm_role_assignment" "deploy_contributor" {
  scope                = var.scope_id
  role_definition_name = "Contributor"
  principal_id         = azuread_service_principal.deploy.object_id
  principal_type       = "ServicePrincipal"
}

resource "azurerm_role_assignment" "deploy_state" {
  scope                = var.state_container_id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azuread_service_principal.deploy.object_id
  principal_type       = "ServicePrincipal"
}
