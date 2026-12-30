# The two logins GitHub Actions uses in this repository, to run bootstrap.
#   plan    pull requests: reads the subscription and bootstrap's state
#   deploy  merges to main: changes anything in the subscription, and creates the logins for projects

module "github_actions_oidc" {
  source = "../modules/github_actions_oidc"

  name        = "bootstrap"
  environment = var.environment

  repository = {
    owner    = "tech4life-labs"
    owner_id = "375677632"
    name     = "azure-terraform-bootstrap"
    id       = "1320398734"
  }

  scope_id           = data.azurerm_subscription.current.id
  state_container_id = azurerm_storage_container.tf_state["bootstrap"].id
}

# Contributor can't give roles to others, but the deploy login has to do that for each project's logins. This role allows
# it, and the condition limits it to the roles below, and to logins rather than people.
locals {
  # Leave out powerful roles such as Owner, because anyone who can merge to main could then hand them out.
  assignable_roles = {
    "Reader"                        = "acdd72a7-3385-48ef-bd42-f606fba81ae7"
    "Contributor"                   = "b24988ac-6180-42a0-ab88-20f7382dd24c"
    "Storage Blob Data Reader"      = "2a2b9908-6ea1-4ae2-8e65-a410df84e7d1"
    "Storage Blob Data Contributor" = "ba92f5b4-2d11-453d-a403-e96b0029c9fe"
  }
  role_ids = join(", ", values(local.assignable_roles))

  # Azure needs the rule twice: for adding a role (checks the request) and for removing one (checks the existing role).
  limit_roles = join(" AND ", [
    for action, source in { write = "@Request", delete = "@Resource" } : join(" ", [
      "((!(ActionMatches{'Microsoft.Authorization/roleAssignments/${action}'})) OR",
      "(${source}[Microsoft.Authorization/roleAssignments:RoleDefinitionId] ForAnyOfAnyValues:GuidEquals {${local.role_ids}} AND",
      "${source}[Microsoft.Authorization/roleAssignments:PrincipalType] ForAnyOfAnyValues:StringEqualsIgnoreCase {'ServicePrincipal'}))",
    ])
  ])
}

resource "azurerm_role_assignment" "deploy_assign_roles" {
  scope                = data.azurerm_subscription.current.id
  role_definition_name = "Role Based Access Control Administrator"
  principal_id         = module.github_actions_oidc.deploy_object_id
  principal_type       = "ServicePrincipal"
  condition            = local.limit_roles
  condition_version    = "2.0"
}

# Permissions in Entra, where the logins themselves live. Microsoft Graph is the API for managing it.
data "azuread_application_published_app_ids" "well_known" {}

data "azuread_service_principal" "msgraph" {
  client_id = data.azuread_application_published_app_ids.well_known.result["MicrosoftGraph"]
}

# Plan reads the logins of projects.
resource "azuread_app_role_assignment" "plan_read_logins" {
  app_role_id         = data.azuread_service_principal.msgraph.app_role_ids["Application.Read.All"]
  principal_object_id = module.github_actions_oidc.plan_object_id
  resource_object_id  = data.azuread_service_principal.msgraph.object_id
}

# Deploy creates logins, and manages only the ones it created. So it can't change its own.
resource "azuread_app_role_assignment" "deploy_manage_logins" {
  app_role_id         = data.azuread_service_principal.msgraph.app_role_ids["Application.ReadWrite.OwnedBy"]
  principal_object_id = module.github_actions_oidc.deploy_object_id
  resource_object_id  = data.azuread_service_principal.msgraph.object_id
}
