## Shared VPC component definition. Per-env terragrunt.hcl files include this
## and override only what differs (CIDR for non-overlap, NAT mode for HA).

terraform {
  source = "${dirname(find_in_parent_folders("terragrunt.hcl"))}/..//modules/vpc"
}

inputs = {
  az_count                = 3
  single_nat_gateway      = true
  enable_flow_logs        = true
  flow_log_retention_days = 30
}
