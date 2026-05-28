## Shared ECS cluster component. "enhanced" Container Insights is on by
## default in every environment so observability is uniform.

terraform {
  source = "${dirname(find_in_parent_folders("terragrunt.hcl"))}/..//modules/ecs-cluster"
}

inputs = {
  container_insights_mode = "enhanced"
}
