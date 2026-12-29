variable "name" {
  description = "Project name, used to name the app registrations"
  type        = string
}

variable "environment" {
  description = "Environment name. Deployments must run in the GitHub environment with this name"
  type        = string
}

variable "repository" {
  description = "GitHub repository trusted to sign in. The numeric IDs are part of GitHub's immutable OIDC subject"
  type = object({
    owner    = string
    owner_id = string
    name     = string
    id       = string
  })

  validation {
    condition     = can(regex("^[0-9]+$", var.repository.id)) && can(regex("^[0-9]+$", var.repository.owner_id))
    error_message = "repository.id and repository.owner_id must be GitHub's numeric IDs."
  }
}

variable "scope_id" {
  description = "What the logins get access to: a project's resource group, or the whole subscription for bootstrap itself"
  type        = string
}

variable "state_container_id" {
  description = "Resource Manager ID of the blob container that holds the project's Terraform state"
  type        = string
}
