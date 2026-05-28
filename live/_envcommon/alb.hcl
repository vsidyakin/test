## Shared ALB component. Deletion protection defaults to off here so the
## first `terragrunt destroy` during demo / tear-down works without manual
## console intervention; flip to true for real production traffic.

terraform {
  source = "${dirname(find_in_parent_folders("terragrunt.hcl"))}/..//modules/alb"
}

dependency "vpc" {
  config_path = "../vpc"

  # Allow `plan` / `validate` to run before the VPC has been applied.
  mock_outputs = {
    vpc_id            = "vpc-mock"
    public_subnet_ids = ["subnet-mock-a", "subnet-mock-b"]
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "init"]
}

inputs = {
  vpc_id                     = dependency.vpc.outputs.vpc_id
  public_subnet_ids          = dependency.vpc.outputs.public_subnet_ids
  enable_deletion_protection = false
}
