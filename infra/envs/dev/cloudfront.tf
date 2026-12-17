# The CloudFront VPC origin connects to the internal ALB over the private network.
data "aws_ec2_managed_prefix_list" "cloudfront" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

module "cloudfront" {
  log_retention_days = local.log_retention_days
  source             = "../../modules/cloudfront"
  prefix             = local.prefix
  alb_arn            = module.alb.arn
  alb_dns            = module.alb.load_balancer_dns
  listener_port      = local.listener_port
  allowed_ipv4       = var.allowed_ipv4
  depends_on         = [module.security, module.networking]
}

moved {
  from = aws_cloudfront_vpc_origin.dev
  to   = module.cloudfront.aws_cloudfront_vpc_origin.main
}

moved {
  from = aws_cloudfront_function.dev
  to   = module.cloudfront.aws_cloudfront_function.main
}

moved {
  from = aws_cloudfront_distribution.dev
  to   = module.cloudfront.aws_cloudfront_distribution.main
}
