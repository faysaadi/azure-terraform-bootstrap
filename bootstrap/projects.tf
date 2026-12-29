resource "azurerm_resource_group" "project" {
  for_each = local.projects

  name     = "rg-${each.key}-${var.name_suffix}"
  location = each.value.location

  tags = merge(module.metadata.tags, { what_is_this = "Resource Group for ${each.key}" })
}

# No prevent_destroy, so projects are easy to remove. Deleted containers can be restored for 30 days.
# tflint-ignore: azurerm_resources_missing_prevent_destroy
resource "azurerm_storage_container" "project" {
  #checkov:skip=CKV2_AZURE_21:Logging every read costs extra, and old versions of the state are kept

  for_each = local.projects

  name                  = each.key
  storage_account_id    = local.state_storage_account_id
  container_access_type = "private"
}

module "github_actions_oidc" {
  source   = "../modules/github_actions_oidc"
  for_each = local.projects

  name               = each.key
  environment        = var.environment
  repository         = each.value.repository
  scope_id           = azurerm_resource_group.project[each.key].id
  state_container_id = azurerm_storage_container.project[each.key].id
}
