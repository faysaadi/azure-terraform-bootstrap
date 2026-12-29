# Storage for all Terraform state: this folder's, bootstrap's and every project's.

resource "azurerm_resource_group" "tf_state" {
  name     = "rg-tfstate-${var.name_suffix}"
  location = var.location

  tags = merge(module.metadata.tags, { what_is_this = "Terraform State Resource Group" })
}

# tflint-ignore: azurerm_resources_missing_prevent_destroy
resource "azurerm_storage_account" "tf_state" {
  #checkov:skip=CKV_AZURE_33:This account has no queues
  #checkov:skip=CKV_AZURE_59:GitHub's runners connect over the internet. Opening the state still needs a role
  #checkov:skip=CKV_AZURE_206:The state doesn't need to survive a regional outage
  #checkov:skip=CKV2_AZURE_1:Azure's own encryption keys are enough here
  #checkov:skip=CKV2_AZURE_33:GitHub's runners can't reach a private endpoint

  name                     = "sttfstate${var.name_suffix}" # must be globally unique, and match the backend blocks
  resource_group_name      = azurerm_resource_group.tf_state.name
  location                 = azurerm_resource_group.tf_state.location
  account_tier             = "Standard"
  account_replication_type = "LRS"
  min_tls_version          = "TLS1_2"

  # No access keys and no public access: only people and logins with a role on it can open the state.
  shared_access_key_enabled       = false
  default_to_oauth_authentication = true
  allow_nested_items_to_be_public = false

  # Keeps old versions, and deleted files and containers can be restored for 30 days.
  blob_properties {
    versioning_enabled = true

    delete_retention_policy {
      days = 30
    }

    container_delete_retention_policy {
      days = 30
    }
  }

  tags = merge(module.metadata.tags, { what_is_this = "Terraform State Storage Account" })
}

# One container per folder. Projects get theirs from bootstrap.
# tflint-ignore: azurerm_resources_missing_prevent_destroy
resource "azurerm_storage_container" "tf_state" {
  #checkov:skip=CKV2_AZURE_21:Logging every read costs extra, and old versions of the state are kept

  for_each = toset(["foundation", "bootstrap"])

  name                  = each.key
  storage_account_id    = azurerm_storage_account.tf_state.id
  container_access_type = "private"
}

# Gives you, the person running this, access to the state. Being Owner isn't enough, because there are no access keys.
resource "azurerm_role_assignment" "state_admin" {
  scope                = azurerm_storage_account.tf_state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = data.azurerm_client_config.current.object_id
}
