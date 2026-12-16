resource "aws_ecs_cluster" "main" {
  name = "${var.prefix}-cluster"

  tags = {
    Name = "${var.prefix}-cluster"
  }
}

resource "aws_cloudwatch_log_group" "app" {
  name              = var.prefix
  retention_in_days = var.log_retention_days

  tags = {
    Name = "${var.prefix}-logs"
  }
}

resource "aws_ecs_task_definition" "url-shortener" {
  family                   = var.prefix
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = "256"
  memory                   = "512"
  execution_role_arn       = aws_iam_role.ecs_task_execution_role.arn
  task_role_arn            = aws_iam_role.ecs_task_role.arn

  container_definitions = jsonencode([
    {
      name      = var.prefix
      image     = var.container_image
      cpu       = 256
      memory    = 512
      essential = true
      portMappings = [{
        containerPort = 8080
        hostPort      = 8080
      }]

      environment = [
        {
          name  = "TABLE_NAME"
          value = var.dynamodb_table_name
        },
        {
          name  = "AWS_DEFAULT_REGION"
          value = "eu-west-2"
        }
      ]

      logConfiguration = {
        logDriver = "awslogs"
        options = {
          "awslogs-group"  = aws_cloudwatch_log_group.app.name
          "awslogs-region" = "eu-west-2"

          "awslogs-stream-prefix" = "ecs"
        }
      }
  }])
}

resource "aws_ecs_service" "main" {
  name            = var.prefix
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.url-shortener.arn
  desired_count   = var.desired_count
  launch_type     = "FARGATE"

  depends_on = [aws_iam_role_policy.execution, aws_iam_role_policy.dynamodb_policy]

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  # The release workflow owns subsequent image revisions.
  lifecycle {
    ignore_changes = [task_definition]
  }

  network_configuration {
    subnets          = var.private_subnet_ids
    security_groups  = var.ecs_sg_id
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = var.ecs_target_group_arn
    container_name   = var.prefix
    container_port   = 8080
  }
}
