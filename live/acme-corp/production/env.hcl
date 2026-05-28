## Per-environment context. Read by the root terragrunt.hcl and merged into
## every component's inputs.

locals {
  company = "acme-corp"
  env     = "production"
}
