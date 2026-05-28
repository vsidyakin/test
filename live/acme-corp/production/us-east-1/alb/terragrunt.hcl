include "root" {
  path = find_in_parent_folders("terragrunt.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("terragrunt.hcl"))}/_envcommon/alb.hcl"
}

inputs = {
  name = "acme-prod-use1-public"
}
