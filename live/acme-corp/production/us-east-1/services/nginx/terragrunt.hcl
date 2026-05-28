include "root" {
  path = find_in_parent_folders("terragrunt.hcl")
}

include "envcommon" {
  path = "${dirname(find_in_parent_folders("terragrunt.hcl"))}/_envcommon/ecs-service-nginx.hcl"
}

inputs = {
  # Host-based routing: the ALB will forward to this service only when the
  # incoming Host header matches. Without a registered DNS name, demo with:
  #   curl -H "Host: nginx.acme-prod.example.com" http://<alb-dns-name>/
  host_headers = [
    "nginx.acme-prod.example.com",
  ]

  listener_rule_priority = 100
}
