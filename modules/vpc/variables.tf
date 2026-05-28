variable "name" {
  description = "Name prefix applied to all VPC resources."
  type        = string
}

variable "cidr_block" {
  description = "Primary CIDR block for the VPC (must accommodate az_count public + az_count private /20 subnets when az_count <= 3)."
  type        = string
  default     = "10.0.0.0/16"
}

variable "az_count" {
  description = "Number of AZs to spread subnets across."
  type        = number
  default     = 3
}

variable "single_nat_gateway" {
  description = "If true, provision a single NAT gateway shared across AZs (cost-optimized). If false, one NAT per AZ (HA)."
  type        = bool
  default     = true
}

variable "enable_flow_logs" {
  description = "Whether to enable VPC flow logs to CloudWatch (REJECT traffic only, for security visibility)."
  type        = bool
  default     = true
}

variable "flow_log_retention_days" {
  description = "CloudWatch retention for VPC flow logs."
  type        = number
  default     = 30
}
