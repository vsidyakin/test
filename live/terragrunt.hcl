## Root Terragrunt configuration.
##
## All live components include this file. It is responsible for three things:
##   1. Loading per-folder context (company/env, account, region) from *.hcl
##      files found by walking up the directory tree.
##   2. Generating a versioned backend.tf that points each component at a
##      distinct key in S3 (so state files never collide across companies,
##      environments, regions, or components).
##   3. Generating a provider.tf that pins the AWS region and asserts the
##      target account ID, so a mis-set AWS_PROFILE can never apply to the
##      wrong account.

locals {
  account_vars = read_terragrunt_config(find_in_parent_folders("account.hcl"))
  region_vars  = read_terragrunt_config(find_in_parent_folders("region.hcl"))
  env_vars     = read_terragrunt_config(find_in_parent_folders("env.hcl"))

  company      = local.env_vars.locals.company
  env          = local.env_vars.locals.env
  account_id   = local.account_vars.locals.account_id
  account_name = local.account_vars.locals.account_name
  aws_region   = local.region_vars.locals.aws_region

  # State bucket and lock table are per-company (one per company keeps blast
  # radius scoped: deleting a bucket only impacts that company). They live in
  # the production account of that company by convention.
  state_bucket   = "${local.company}-tfstate-${local.account_id}"
  state_lock_tbl = "${local.company}-tfstate-locks"

  common_tags = {
    Company     = local.company
    Environment = local.env
    Account     = local.account_name
    ManagedBy   = "Terragrunt"
  }
}

remote_state {
  backend = "s3"
  generate = {
    path      = "backend.tf"
    if_exists = "overwrite_terragrunt"
  }
  config = {
    bucket         = local.state_bucket
    key            = "${path_relative_to_include()}/terraform.tfstate"
    region         = local.aws_region
    encrypt        = true
    dynamodb_table = local.state_lock_tbl
  }
}

generate "provider" {
  path      = "provider.tf"
  if_exists = "overwrite_terragrunt"
  contents  = <<EOF
provider "aws" {
  region              = "${local.aws_region}"
  allowed_account_ids = ["${local.account_id}"]

  default_tags {
    tags = ${jsonencode(local.common_tags)}
  }
}
EOF
}

## Version pinning lives in each module's main.tf (the standard module-author
## pattern). The root config used to generate a versions.tf too, but that
## caused "Duplicate required providers configuration" errors at init —
## Terraform only allows one such block per module.

inputs = merge(
  local.account_vars.locals,
  local.region_vars.locals,
  local.env_vars.locals,
  {
    common_tags = local.common_tags
  },
)
