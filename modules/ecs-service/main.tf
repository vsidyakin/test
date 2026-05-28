## ECS service module — runs one containerized service on a Fargate cluster,
## attached to a shared ALB via host-header routing.
##
## Responsibilities owned by this module:
##   - CloudWatch log group with retention (application logs)
##   - Execution role (pulls image, writes logs) + task role (app-level IAM,
##     empty for nginx but production-correct to keep separate)
##   - Task security group (ingress only from the ALB SG on the app port)
##   - Target group + listener rule on the supplied ALB listener
##   - Task definition (Fargate, awslogs driver)
##   - ECS service with rolling deploy + ALB load_balancer block
##
## Container Insights (cluster-level setting) produces the "enhanced
## container metrics" automatically; no per-service setup is required for
## those metrics to appear. The log group below carries the *application*
## logs only.

terraform {
  required_version = ">= 1.5.0"
  required_providers {
    aws = { source = "hashicorp/aws", version = "~> 5.50" }
  }
}

data "aws_region" "current" {}

locals {
  log_group_name = "/aws/ecs/${var.cluster_name}/${var.service_name}"
}

## --- Logging ---------------------------------------------------------------

resource "aws_cloudwatch_log_group" "this" {
  name              = local.log_group_name
  retention_in_days = var.log_retention_days
}

## --- IAM -------------------------------------------------------------------

data "aws_iam_policy_document" "ecs_assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

resource "aws_iam_role" "execution" {
  name               = "${var.service_name}-exec"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

resource "aws_iam_role_policy_attachment" "execution_managed" {
  role       = aws_iam_role.execution.name
  policy_arn = "arn:aws:iam::aws:policy/service-role/AmazonECSTaskExecutionRolePolicy"
}

resource "aws_iam_role" "task" {
  name               = "${var.service_name}-task"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
}

## --- Networking ------------------------------------------------------------

resource "aws_security_group" "tasks" {
  name        = "${var.service_name}-tasks"
  description = "ECS tasks for ${var.service_name}: ingress from ALB only."
  vpc_id      = var.vpc_id

  ingress {
    description     = "From ALB on container port"
    from_port       = var.container_port
    to_port         = var.container_port
    protocol        = "tcp"
    security_groups = [var.alb_sg_id]
  }

  egress {
    description = "All outbound (image pulls, AWS APIs, etc.)"
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "${var.service_name}-tasks" }
}

## --- Load balancing --------------------------------------------------------

resource "aws_lb_target_group" "this" {
  name        = var.service_name
  port        = var.container_port
  protocol    = "HTTP"
  vpc_id      = var.vpc_id
  target_type = "ip"

  health_check {
    enabled             = true
    path                = var.health_check_path
    matcher             = "200-399"
    interval            = 30
    timeout             = 5
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }

  deregistration_delay = 30

  lifecycle {
    # Target groups can't be replaced while attached to a listener rule;
    # this lets Terraform create the new one before destroying the old.
    create_before_destroy = true
  }
}

resource "aws_lb_listener_rule" "host" {
  listener_arn = var.listener_arn
  priority     = var.listener_rule_priority

  condition {
    host_header {
      values = var.host_headers
    }
  }

  action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.this.arn
  }
}

## --- Task definition + service --------------------------------------------

resource "aws_ecs_task_definition" "this" {
  family                   = var.service_name
  cpu                      = var.task_cpu
  memory                   = var.task_memory
  network_mode             = "awsvpc"
  requires_compatibilities = ["FARGATE"]
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  runtime_platform {
    operating_system_family = "LINUX"
    cpu_architecture        = var.cpu_architecture
  }

  container_definitions = jsonencode([
    {
      name      = var.service_name
      image     = var.container_image
      essential = true
      portMappings = [
        {
          containerPort = var.container_port
          protocol      = "tcp"
        },
      ]
      environment = [
        for k, v in var.container_environment : { name = k, value = v }
      ]
      logConfiguration = {
        logDriver = "awslogs"
        options = {
          awslogs-group         = aws_cloudwatch_log_group.this.name
          awslogs-region        = data.aws_region.current.name
          awslogs-stream-prefix = "ecs"
        }
      }
    },
  ])
}

resource "aws_ecs_service" "this" {
  name            = var.service_name
  cluster         = var.cluster_arn
  task_definition = aws_ecs_task_definition.this.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"
  propagate_tags  = "SERVICE"

  deployment_minimum_healthy_percent = 50
  deployment_maximum_percent         = 200

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = [aws_security_group.tasks.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.this.arn
    container_name   = var.service_name
    container_port   = var.container_port
  }

  # When task_definition is updated, ECS handles the rolling deploy. We don't
  # want Terraform fighting external scaling (autoscaling groups, ECS deploy
  # tooling) by clobbering desired_count on every plan; ignore it here.
  lifecycle {
    ignore_changes = [desired_count]
  }

  depends_on = [aws_lb_listener_rule.host]
}
