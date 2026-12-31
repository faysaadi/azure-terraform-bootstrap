locals {
  # Created by foundation/. Built from its name, because looking it up needs permission to list its keys.
  state_storage_account_id = "${data.azurerm_subscription.current.id}/resourceGroups/rg-tfstate-${var.name_suffix}/providers/Microsoft.Storage/storageAccounts/sttfstate${var.name_suffix}"

  # In each of its environments, a project gets a resource group, a state container and a pair of CI identities.
  # Don't change a project's location later: that deletes its resource group with everything in it, and creates it again.
  all_projects = {
    shared = {
      location     = "eastus"
      environments = ["prod"]
      repository = {
        owner    = "tech4life-labs"
        owner_id = "375677632"
        name     = "azure-terraform-shared"
        id       = "1515654374"
      }
    }

    "chatapp-infra" = {
      location     = "eastus2"
      environments = ["prod"]
      repository = {
        owner    = "tech4life-labs"
        owner_id = "375677632"
        name     = "chatapp-infrastructure"
        id       = "1518651955"
      }
    }
  }

  projects = { for name, project in local.all_projects : name => project if contains(project.environments, var.environment) }
}
