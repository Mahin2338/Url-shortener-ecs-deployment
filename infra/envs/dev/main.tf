locals {
  log_retention_days = 7
  listener_port      = 8080
  environment        = "dev"
  prefix             = "url-shortener-${local.environment}"
}

module "networking" {
  log_retention_days  = local.log_retention_days
  source              = "../../modules/networking"
  prefix              = local.prefix
  vpc_cidr            = "10.10.0.0/16"
  vpc_endpoints_sg_id = module.security.vpc_endpoints_sg_id
}

module "security" {
  listener_port         = local.listener_port
  origin_prefix_list_id = data.aws_ec2_managed_prefix_list.cloudfront.id
  gateway_prefix_lists  = module.networking.gateway_prefix_lists
  source                = "../../modules/security-groups"
  prefix                = local.prefix
  vpc_id                = module.networking.vpc_id
  app_port              = var.app_port
}

module "dynamodb" {
  source              = "../../modules/dynamodb"
  deletion_protection = false
  prefix              = local.prefix
}

module "ecr" {
  enable_github = var.enable_github
  environment   = local.environment
  source        = "../../modules/ecr"
  prefix        = local.prefix
}

module "ecs" {
  github_role_name     = module.ecr.github_role_name
  repository_arn       = module.ecr.repository_arn
  source               = "../../modules/ecs"
  prefix               = local.prefix
  desired_count        = 1
  log_retention_days   = local.log_retention_days
  container_image      = "${module.ecr.ecr_repository_url}:${var.image_tag}"
  dynamodb_table_name  = module.dynamodb.dynamodb_table_name
  dynamodb_table_arn   = module.dynamodb.dynamodb_table_arn
  ecs_sg_id            = [module.security.ecs_sg_id]
  private_subnet_ids   = module.networking.private_subnet_ids
  ecs_target_group_arn = module.alb.blue_target_group_arn
}

module "alb" {
  listener_port      = local.listener_port
  source             = "../../modules/alb"
  prefix             = local.prefix
  vpc_id             = module.networking.vpc_id
  alb_sg_id          = module.security.alb_sg_id
  private_subnet_ids = module.networking.private_subnet_ids
}
