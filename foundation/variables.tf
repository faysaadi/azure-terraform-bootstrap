# The environment and suffix must be the same as in ../bootstrap/variables.tf.

variable "environment" {
  description = "Environment name. Also the name of its GitHub environment"
  type        = string
  default     = "prod"
}

variable "name_suffix" {
  description = "Suffix for resource names, unique per environment"
  type        = string
  default     = "prd1"
}

variable "location" {
  description = "The Azure region for the Terraform state storage. Projects set their own"
  type        = string
  default     = "eastus"
}
