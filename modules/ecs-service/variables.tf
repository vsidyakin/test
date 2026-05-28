variable "service_name" {
  description = "Service name. Used as the basis for IAM, SG, log group, task family, and target group names."
  type        = string
}

variable "cluster_name" {
  description = "Name of the ECS cluster (for log-group path)."
  type        = string
}

variable "cluster_arn" {
  description = "ARN of the ECS cluster the service will run on."
  type        = string
}

variable "vpc_id" {
  description = "VPC the service runs in."
  type        = string
}

variable "private_subnet_ids" {
  description = "Private subnet IDs where ECS tasks (ENIs) will be placed."
  type        = list(string)
}

variable "alb_sg_id" {
  description = "Security group ID of the ALB — task SG ingress will be locked to this."
  type        = string
}

variable "listener_arn" {
  description = "ARN of the ALB listener that the host-header rule attaches to."
  type        = string
}

variable "listener_rule_priority" {
  description = "Listener rule priority (1-50000). Must be unique per listener across all services."
  type        = number
}

variable "host_headers" {
  description = "List of Host header values to match (supports wildcards). At least one entry required."
  type        = list(string)

  validation {
    condition     = length(var.host_headers) > 0
    error_message = "host_headers must contain at least one value."
  }
}

variable "container_image" {
  description = "Container image reference (e.g. nginx:stable, or an ECR URI)."
  type        = string
}

variable "container_port" {
  description = "Port the container listens on."
  type        = number
}

variable "container_environment" {
  description = "Environment variables to inject into the container."
  type        = map(string)
  default     = {}
}

variable "desired_count" {
  description = "Number of task replicas to run on initial deploy. Subsequent changes are ignored (managed by autoscaling / external tooling)."
  type        = number
  default     = 2
}

variable "task_cpu" {
  description = "Task-level CPU units. Must be a valid Fargate CPU value (256, 512, 1024, ...)."
  type        = number
  default     = 256
}

variable "task_memory" {
  description = "Task-level memory in MiB. Must pair with task_cpu per Fargate's allowed combinations."
  type        = number
  default     = 512
}

variable "cpu_architecture" {
  description = "CPU architecture (X86_64 or ARM64). ARM64 is cheaper on Fargate."
  type        = string
  default     = "X86_64"
}

variable "health_check_path" {
  description = "HTTP path the target group uses for health checks."
  type        = string
  default     = "/"
}

variable "log_retention_days" {
  description = "CloudWatch log retention for the service's application log group."
  type        = number
  default     = 30
}
