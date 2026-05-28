include "root" {
  path = find_in_parent_folders("terragrunt.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("terragrunt.hcl"))}/_envcommon/ecs-cluster.hcl"
}

inputs = {
  # Cluster name "services" matches the assignment: "deploy nginx web server
  # to 'services' ECS". Other workload classes (batch, jobs) would get their
  # own clusters under this same env, instantiated similarly.
  name = "services"
}
