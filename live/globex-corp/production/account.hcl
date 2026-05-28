## A separate company entirely. Lives in its own AWS account (and would
## have its own state bucket — see the state_bucket calculation in
## live/terragrunt.hcl). Demonstrates the repo's multi-tenancy.
##
## The account ID is read from AWS_TARGET_ACCOUNT_ID.

locals {
  account_name = "globex-corp-production"
  account_id   = get_env("AWS_TARGET_ACCOUNT_ID")
}
