## Per-account context. Each environment maps to exactly one AWS account.
## The account ID is read from the AWS_TARGET_ACCOUNT_ID environment variable
## (not committed to the repo) so this code applies on any machine without
## modification — just `export AWS_TARGET_ACCOUNT_ID=...` before running
## terragrunt. The `allowed_account_ids` provider assertion then refuses to
## operate against any account other than the one in the env var.

locals {
  account_name = "acme-corp-production"
  account_id   = get_env("AWS_TARGET_ACCOUNT_ID")
}
