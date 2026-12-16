locals {
  environment = "prod"
  prefix      = "url-shortener-${local.environment}"
}

module "networking" {
  source              = "../../modules/networking"
  prefix              = local.prefix
  vpc_cidr            = "10.20.0.0/16"
  vpc_endpoints_sg_id = module.security.vpc_endpoints_sg_id
}

module "security" {
  gateway_prefix_lists = module.networking.gateway_prefix_lists
  source               = "../../modules/security-groups"
  prefix               = local.prefix
  vpc_id               = module.networking.vpc_id
  app_port             = var.app_port
}

module "dynamodb" {
  source              = "../../modules/dynamodb"
  deletion_protection = true
  prefix              = local.prefix
}

module "ecr" {
  environment = local.environment
  source      = "../../modules/ecr"
  prefix      = local.prefix
}

module "ecs" {
  github_role_name     = module.ecr.github_role_name
  repository_arn       = module.ecr.repository_arn
  source               = "../../modules/ecs"
  prefix               = local.prefix
  desired_count        = 2
  log_retention_days   = 30
  container_image      = "${module.ecr.ecr_repository_url}:${var.image_tag}"
  dynamodb_table_name  = module.dynamodb.dynamodb_table_name
  dynamodb_table_arn   = module.dynamodb.dynamodb_table_arn
  ecs_sg_id            = [module.security.ecs_sg_id]
  private_subnet_ids   = module.networking.private_subnet_ids
  ecs_target_group_arn = module.alb.blue_target_group_arn
  depends_on           = [module.alb]
}

module "alb" {
  source            = "../../modules/alb"
  prefix            = local.prefix
  vpc_id            = module.networking.vpc_id
  alb_sg_id         = module.security.alb_sg_id
  public_subnet_ids = module.networking.public_subnet_ids
}
