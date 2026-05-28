include "root" {
  path = find_in_parent_folders("terragrunt.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("terragrunt.hcl"))}/_envcommon/vpc.hcl"
}

inputs = {
  name       = "acme-prod-use1"
  cidr_block = "10.10.0.0/16"
}
