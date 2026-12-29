output "plan_client_id" {
  description = "Client ID of the plan identity"
  value       = azuread_application_registration.plan.client_id
}

output "deploy_client_id" {
  description = "Client ID of the deploy identity"
  value       = azuread_application_registration.deploy.client_id
}

output "plan_object_id" {
  description = "Object ID of the plan identity"
  value       = azuread_service_principal.plan.object_id
}

output "deploy_object_id" {
  description = "Object ID of the deploy identity"
  value       = azuread_service_principal.deploy.object_id
}
