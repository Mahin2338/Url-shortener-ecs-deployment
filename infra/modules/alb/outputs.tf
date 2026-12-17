output "blue_target_group_arn" {
  value      = aws_lb_target_group.blue.arn
  depends_on = [aws_alb_listener.name]
}

output "load_balancer_dns" {
  value = aws_lb.main.dns_name
}

output "arn" {
  value      = aws_lb.main.arn
  depends_on = [aws_alb_listener.name]
}
