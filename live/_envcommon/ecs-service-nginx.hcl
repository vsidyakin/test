## Shared definition for the vanilla nginx service on the "services" cluster.
## Per-env overrides set the host_headers and any scaling adjustments.

terraform {
  source = "${dirname(find_in_parent_folders("terragrunt.hcl"))}/..//modules/ecs-service"
}

dependency "vpc" {
  config_path = "../../vpc"
  mock_outputs = {
    vpc_id             = "vpc-mock"
    private_subnet_ids = ["subnet-mock-a", "subnet-mock-b"]
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "init"]
}

dependency "cluster" {
  config_path = "../../ecs-cluster"
  mock_outputs = {
    cluster_name = "services-mock"
    cluster_arn  = "arn:aws:ecs:us-east-1:000000000000:cluster/services-mock"
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "init"]
}

dependency "alb" {
  config_path = "../../alb"
  mock_outputs = {
    alb_sg_id         = "sg-mock"
    http_listener_arn = "arn:aws:elasticloadbalancing:us-east-1:000000000000:listener/app/mock/0/0"
  }
  mock_outputs_allowed_terraform_commands = ["plan", "validate", "init"]
}

inputs = {
  service_name = "nginx"

  vpc_id             = dependency.vpc.outputs.vpc_id
  private_subnet_ids = dependency.vpc.outputs.private_subnet_ids

  cluster_name = dependency.cluster.outputs.cluster_name
  cluster_arn  = dependency.cluster.outputs.cluster_arn

  alb_sg_id    = dependency.alb.outputs.alb_sg_id
  listener_arn = dependency.alb.outputs.http_listener_arn

  container_image = "nginx:stable"
  container_port  = 80

  desired_count    = 2
  task_cpu         = 256
  task_memory      = 512
  cpu_architecture = "X86_64"

  health_check_path  = "/"
  log_retention_days = 30
}
