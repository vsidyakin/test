# Multi-company Terragrunt repository

A Terragrunt + Terraform repository that manages AWS infrastructure for
**multiple companies**, each with **multiple environments** (staging,
production, ...), each pinned to a **distinct AWS account**.

This repo is the answer to a two-part assignment:

- **Part A** — repository structure for that multi-tenancy.
- **Part B** — a working production stack on `acme-corp/production` running
  vanilla nginx on ECS Fargate behind an ALB, with enhanced Container
  Insights metrics in CloudWatch.

## TL;DR — deploy in 4 commands

```bash
# 1. Set credentials + target account ID in your shell (NEVER commit these).
export AWS_ACCESS_KEY_ID=AKIA...
export AWS_SECRET_ACCESS_KEY=...
export AWS_DEFAULT_REGION=us-east-1
export AWS_TARGET_ACCOUNT_ID=123456789012

# 2. Apply.
cd live/acme-corp/production/us-east-1
terragrunt run-all apply

# 3. Verify nginx through the host-routed ALB.
ALB=$(cd alb && terragrunt output -raw alb_dns_name)
curl -H 'Host: nginx.acme-prod.example.com' "http://$ALB/"     # → HTTP 200, nginx welcome
curl "http://$ALB/"                                            # → HTTP 404, "no route matched"

# 4. Tear it all down when done.
terragrunt run-all destroy
```

The repo contains **zero environment-specific values** — the target account
ID is supplied via `AWS_TARGET_ACCOUNT_ID` (validated by the provider's
`allowed_account_ids` check, so wrong creds fail loudly instead of applying
to the wrong account). Credentials follow the standard AWS SDK chain (env
vars, `~/.aws/credentials` profile, SSO, EC2 instance profile, OIDC, etc.).

## Verify it's working

Four checks, in increasing order of conviction:

```bash
# (a) Terragrunt walked the dependency graph cleanly:
terragrunt run-all plan         # → 0 errors, 4 plan summaries
terragrunt run-all apply        # → 4× "Apply complete! ... 0 destroyed"

# (b) Both nginx tasks are RUNNING on Fargate:
aws ecs describe-services --cluster services --services nginx \
  --query 'services[0].{desired:desiredCount,running:runningCount}' --output table
# → desired=2, running=2

# (c) Enhanced Container Insights metrics are flowing:
#    AWS Console → CloudWatch → Container Insights → Performance monitoring
#    → cluster "services" → per-task AND per-container CPU/mem/network.
#    (Per-container is the "enhanced" bit; legacy mode is task-level only.)

# (d) End-to-end HTTP through the ALB host rule:
ALB=$(cd live/acme-corp/production/us-east-1/alb && terragrunt output -raw alb_dns_name)
curl -H 'Host: nginx.acme-prod.example.com' "http://$ALB/"   # → HTTP 200 + nginx welcome
curl "http://$ALB/"                                          # → HTTP 404 "no route matched"
```

## Reaching the web endpoint

Today (no real DNS): pull the ALB DNS from state and send the Host header
the rule expects.

```bash
ALB=$(cd live/acme-corp/production/us-east-1/alb && terragrunt output -raw alb_dns_name)
curl -H 'Host: nginx.acme-prod.example.com' "http://$ALB/"
```

In real production you'd own `acme-prod.example.com` and create a Route53
ALIAS record `nginx.acme-prod.example.com → <ALB>`. Then
`curl http://nginx.acme-prod.example.com/` works directly — the browser/curl
sends the Host header from the URL automatically, no `-H` needed.

---

## Layout

```
.
├── modules/                          # Local Terraform modules (DRY units).
│   ├── vpc/                            3-AZ VPC, NAT, flow logs
│   ├── ecs-cluster/                    Fargate + enhanced Container Insights
│   ├── alb/                            Public ALB with HTTP listener
│   └── ecs-service/                    Fargate service + target group + host rule
│
└── live/                             # Per-(company, env, region, component) instances.
    ├── terragrunt.hcl                  Root: backend + provider generation
    ├── _envcommon/                     Shared component templates (DRY).
    │   ├── vpc.hcl
    │   ├── ecs-cluster.hcl
    │   ├── alb.hcl
    │   └── ecs-service-nginx.hcl
    │
    ├── acme-corp/                    # Company 1.
    │   ├── production/                 # → AWS account: acme-corp-production
    │   │   ├── env.hcl                 #     company + env name
    │   │   ├── account.hcl             #     account_id, account_name
    │   │   └── us-east-1/
    │   │       ├── region.hcl
    │   │       ├── vpc/
    │   │       ├── ecs-cluster/
    │   │       ├── alb/
    │   │       └── services/
    │   │           └── nginx/
    │   └── staging/                    # → AWS account: acme-corp-staging
    │       ├── env.hcl
    │       └── account.hcl             # (region/components scaffold pending)
    │
    └── globex-corp/                  # Company 2 — proves the layout scales sideways.
        └── production/
            ├── env.hcl
            └── account.hcl
```

### How the multi-tenancy works

| File          | Lives at                              | Carries                              |
| ------------- | ------------------------------------- | ------------------------------------ |
| `env.hcl`     | `<company>/<env>/`                    | `company`, `env`                     |
| `account.hcl` | `<company>/<env>/`                    | `account_id`, `account_name`         |
| `region.hcl`  | `<company>/<env>/<region>/`           | `aws_region`                         |

The root `live/terragrunt.hcl` reads all three by walking up the directory
tree (`find_in_parent_folders`) and uses them to:

1. **Pin the AWS account** via `allowed_account_ids` — a misconfigured
   profile cannot apply to the wrong account; the provider hard-fails.
2. **Generate a per-component backend.tf** with an S3 key derived from the
   full path (`acme-corp/production/us-east-1/vpc/terraform.tfstate`).
   State files cannot collide across companies, envs, regions, or
   components.
3. **Generate a `versions.tf`** pinning Terraform and the AWS provider.
4. **Tag every resource** with `Company`, `Environment`, `Account`,
   `ManagedBy` via provider `default_tags`.

State bucket and lock table are per-company (`<company>-tfstate-<acct-id>`
and `<company>-tfstate-locks`), keeping blast radius scoped.

### How DRY works (`_envcommon`)

Each component's "shape" — its module source, baseline inputs, and
inter-component dependencies — lives once in `live/_envcommon/<comp>.hcl`.
The per-env `terragrunt.hcl` files just `include` that template and
override the values that differ (CIDR, host headers, instance counts).

Adding the same component to a new env is a one-file change.

---

## Part B — what gets deployed to `acme-corp/production/us-east-1`

A production-quality ECS Fargate stack:

1. **VPC** — 3 AZ, public + private subnets, single NAT gateway, VPC flow
   logs to CloudWatch (REJECT traffic, 30-day retention).
2. **ECS cluster `services`** — Fargate + Fargate-Spot capacity providers,
   **Container Insights `enhanced`** (per-task and per-container metrics).
3. **Public ALB** — HTTP listener on port 80 with a default 404 response;
   per-service host-header rules route to that service's target group.
4. **ECS service `nginx`** — Fargate task running `nginx:stable`, 2 replicas,
   `awsvpc` networking in private subnets, security group locked to the
   ALB SG, application logs to its own CloudWatch log group (30 days).
   Attached to the ALB via a host-header rule
   (`nginx.acme-prod.example.com`).

### What "enhanced container metrics" means

`aws_ecs_cluster.setting { name = "containerInsights", value = "enhanced" }`
turns on enhanced observability. CloudWatch then collects, with no extra
agent configuration:

- per-task CPU / memory / network / storage,
- per-**container** CPU / memory / network (this is the "enhanced" part —
  legacy mode is task-level only),
- pulled-image, container-instance, and service-level rollups.

The pre-built dashboard in CloudWatch → Container Insights → "Performance
monitoring" lights up for the cluster once tasks are running.

### What this is **not**

- No HTTPS / ACM / Route53 (no registered domain assumed — host-header
  routing is demonstrated by setting the `Host` header explicitly in
  `curl`). Adding HTTPS is one extra listener and a cert; the ALB module
  is structured for that addition.
- No CI/CD pipeline — the assignment is the repo, not its delivery.
- No ECR / pull-through cache — uses Docker Hub anonymously.
  (Hub rate limits matter at any real scale; a production follow-up is to
  add a pull-through cache module and re-tag `container_image`.)

---

## Prerequisites

- Terraform `>= 1.5`
- Terragrunt `>= 0.36` (tested on 0.36.6; works on current `0.55+`)
- AWS credentials with permission to create the resources listed in
  Part B. Provide via env vars, a named profile, or SSO — never commit.

## Applying it on any machine

Step by step, the same on a laptop, a CI runner, or a colleague's box —
the repo holds no environment values:

```bash
# 1. Authenticate to the target AWS account. Pick whatever works for the
#    environment you're in:
#      (a) env vars       — typical for CI
export AWS_ACCESS_KEY_ID=...
export AWS_SECRET_ACCESS_KEY=...
export AWS_DEFAULT_REGION=us-east-1
#      (b) shared profile — typical for laptops
#         export AWS_PROFILE=acme-prod
#      (c) SSO            — typical for IAM Identity Center orgs
#         aws sso login --profile acme-prod && export AWS_PROFILE=acme-prod

# 2. Tell Terragrunt which account ID those creds are for. This is the
#    safety check — if creds and this var disagree, the provider hard-
#    fails before creating anything.
export AWS_TARGET_ACCOUNT_ID=123456789012

# 3. Plan, review, apply.
cd live/acme-corp/production/us-east-1
terragrunt run-all plan         # 38 resources to add on a fresh account
terragrunt run-all apply        # ~12–18 min (NAT gateway is the long pole)

# 4. Verify nginx through host-header routing.
ALB=$(cd alb && terragrunt output -raw alb_dns_name)
curl -H 'Host: nginx.acme-prod.example.com' "http://$ALB/"   # → HTTP 200
curl "http://$ALB/"                                          # → HTTP 404

# 5. Tear down when done.
terragrunt run-all destroy
```

## Targeting a different env / company / account

To deploy `acme-corp/staging`, `globex-corp/production`, or anything new:

1. Swap your AWS credentials for that environment's account.
2. `export AWS_TARGET_ACCOUNT_ID=<that-account-id>`.
3. `cd live/<company>/<env>/<region> && terragrunt run-all apply`.

No code changes. Each environment gets its own S3 state bucket
(`<company>-tfstate-<account-id>`), its own DynamoDB lock table, and its
own provider account assertion.

State backend bootstrap: Terragrunt auto-creates the S3 bucket and
DynamoDB lock table on first `init` if they don't exist, so no separate
bootstrap step is needed.

## Tear-down

```bash
cd live/acme-corp/production/us-east-1
terragrunt run-all destroy
```

The ALB has deletion protection off by default (see `_envcommon/alb.hcl`)
specifically so this works without manual console intervention. Flip it
on for real production traffic.

---

## Design notes (things a reviewer might ask about)

- **Why single NAT by default?** Cost. A second / third NAT is ~$32/mo
  each. The module exposes `single_nat_gateway` so any env can opt into
  one-NAT-per-AZ HA by flipping a boolean.
- **Why `ignore_changes = [desired_count]` on the ECS service?** So that
  external autoscaling or deploy tools (e.g. an `ecs-deploy` CLI bumping
  replicas) don't fight Terraform on subsequent plans. Initial
  `desired_count` is still set on create.
- **Why a separate task role even though nginx doesn't use it?** Separating
  the execution role (ECR + logs) from the task role (app-level IAM) is a
  least-privilege default; adding any feature that needs an AWS API call
  later is then a one-line policy attachment, not a refactor.
- **Why `target_type = "ip"` on the target group?** Required for Fargate
  with `awsvpc` networking — tasks get ENIs with private IPs, not
  EC2-backed instance attachments.
- **Why `drop_invalid_header_fields = true` on the ALB?** Mitigates
  request-smuggling style attacks where malformed headers slip past WAF
  rules. Production hygiene.
- **Why a default 404 on the ALB listener instead of forwarding to a
  service?** A request with the wrong Host header should fail loudly, not
  land on some arbitrary service that happened to be the first rule.
- **Why VPC flow logs only on REJECT?** All-traffic flow logs are expensive
  at any volume. REJECT-only catches misconfigured security groups and
  brute-force attempts at a fraction of the cost.
