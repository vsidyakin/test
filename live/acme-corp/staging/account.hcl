## Staging environment: distinct AWS account from production, enforcing the
## "different aws account for each environment" requirement.
##
## The account ID is read from AWS_TARGET_ACCOUNT_ID — switching from
## prod to staging means switching the env var (and the AWS creds) to the
## staging account's values, not editing this file.

locals {
  account_name = "acme-corp-staging"
  account_id   = get_env("AWS_TARGET_ACCOUNT_ID")
}
