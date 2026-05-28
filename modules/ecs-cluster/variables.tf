variable "name" {
  description = "Name of the ECS cluster."
  type        = string
}

variable "container_insights_mode" {
  description = "Container Insights mode. 'enhanced' enables enhanced observability (per-container metrics); 'enabled' is the legacy basic mode; 'disabled' turns it off."
  type        = string
  default     = "enhanced"

  validation {
    condition     = contains(["enhanced", "enabled", "disabled"], var.container_insights_mode)
    error_message = "container_insights_mode must be one of: enhanced, enabled, disabled."
  }
}
