output "app_url" { value = "http://${module.alb.load_balancer_dns}" }
output "ecr_repository_url" { value = module.ecr.ecr_repository_url }
output "table_name" { value = module.dynamodb.dynamodb_table_name }
output "cluster_name" { value = module.ecs.cluster_name }
output "service_name" { value = module.ecs.service_name }
output "github_role_arn" { value = module.ecr.github_role_arn }
