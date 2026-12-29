output "projects" {
  description = "Values each project's repository needs for its backend and GitHub secrets"
  value = {
    for name, oidc in module.github_actions_oidc : name => {
      plan_client_id       = oidc.plan_client_id
      deploy_client_id     = oidc.deploy_client_id
      resource_group_name  = azurerm_resource_group.project[name].name
      state_container_name = azurerm_storage_container.project[name].name
    }
  }
}
