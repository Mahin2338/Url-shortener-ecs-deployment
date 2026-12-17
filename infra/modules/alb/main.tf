resource "aws_lb" "main" {
  name                       = "${var.prefix}-alb"
  drop_invalid_header_fields = true
  internal                   = true
  load_balancer_type         = "application"
  security_groups            = [var.alb_sg_id]
  subnets                    = var.private_subnet_ids

  tags = {
    Name = "${var.prefix}-alb"
  }
}

resource "aws_lb_target_group" "blue" {
  name        = "${var.prefix}-blue"
  port        = 8080
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = var.vpc_id

  lifecycle {
    create_before_destroy = true
  }

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 30
    path                = "/healthz"
    protocol            = "HTTP"
    timeout             = 5
    matcher             = "200"
  }

  tags = {
    Name = "${var.prefix}-blue-tg"
  }
}

resource "aws_lb_target_group" "green" {
  name        = "${var.prefix}-green"
  port        = 8080
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = var.vpc_id

  health_check {
    enabled             = true
    healthy_threshold   = 2
    unhealthy_threshold = 2
    interval            = 30
    path                = "/healthz"
    protocol            = "HTTP"
    timeout             = 5
    matcher             = "200"
  }

  tags = {
    Name = "${var.prefix}-green-tg"
  }
}

# TLS terminates at CloudFront. Only the private VPC origin uses HTTP.
#trivy:ignore:AVD-AWS-0054:exp:2027-03-17
resource "aws_alb_listener" "name" {
  load_balancer_arn = aws_lb.main.arn
  port              = var.listener_port
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.blue.arn
  }
}
