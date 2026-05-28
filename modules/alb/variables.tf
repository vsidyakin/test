variable "name" {
  description = "Name of the ALB (also used as a prefix for related resources)."
  type        = string
}

variable "vpc_id" {
  description = "VPC the ALB will live in."
  type        = string
}

variable "public_subnet_ids" {
  description = "Public subnet IDs the ALB will be attached to (at least two AZs)."
  type        = list(string)
}

variable "enable_deletion_protection" {
  description = "If true, prevents accidental deletion of the ALB via Terraform/Console."
  type        = bool
  default     = false
}
