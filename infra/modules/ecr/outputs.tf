output "ecr_repository_url" {
  value = aws_ecr_repository.url-shortener.repository_url
}

output "repository_arn" { value = aws_ecr_repository.url-shortener.arn }
output "github_role_arn" { value = aws_iam_role.github.arn }
output "github_role_name" { value = aws_iam_role.github.name }
