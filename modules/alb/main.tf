## ALB module — internet-facing Application Load Balancer.
##
## Defines the shared ALB and a single HTTP listener (port 80). Per-service
## host-header routing rules and target groups live in the ecs-service
## module so each service owns its own routing decision.
##
## The default listener action returns a 404 — un-routed Host headers must
## fail loudly rather than silently hit some other service.
##
## HTTPS / ACM is intentionally omitted for this initial cut; adding it is
## one aws_lb_listener on 443 plus a redirect rule. Leaving HTTP-only keeps
## the demo applyable without a registered domain.

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.50" }
  }
}

resource "aws_security_group" "alb" {
  name        = "${var.name}-alb"
  description = "Allow inbound HTTP traffic to the ${var.name} ALB."
  vpc_id      = var.vpc_id

  ingress {
    description = "HTTP from internet"
    from_port   = 80
    to_port     = 80
    protocol    = "tcp"
    cidr_blocks = ["0.0.0.0/0"]
  }

  egress {
    description = "All outbound (to ECS tasks in private subnets)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.name}-alb" }
}

resource "aws_lb" "this" {
  name               = var.name
  load_balancer_type = "application"
  internal           = false
  subnets            = var.public_subnet_ids
  security_groups    = [aws_security_group.alb.id]

  drop_invalid_header_fields = true
  enable_deletion_protection = var.enable_deletion_protection
  idle_timeout               = 60
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.this.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "no route matched"
      status_code  = "404"
    }
  }
}
