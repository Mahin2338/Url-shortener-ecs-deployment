variable "github_role_name" { type = string }

resource "aws_iam_role_policy" "release" {
  count = var.github_role_name == null ? 0 : 1
  name  = "release-service"
  role  = var.github_role_name
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["ecs:DescribeServices", "ecs:UpdateService"]
        Resource = aws_ecs_service.main.id
      },
      {
        Effect   = "Allow"
        Action   = "ecs:RegisterTaskDefinition"
        Resource = "arn:aws:ecs:eu-west-2:${data.aws_caller_identity.current.account_id}:task-definition/${var.prefix}:*"
      },
      {
        Effect    = "Allow"
        Action    = "ecs:DescribeTaskDefinition"
        Resource  = "*"
        Condition = { StringEquals = { "aws:RequestedRegion" = "eu-west-2" } }
      },
      {
        Effect    = "Allow"
        Action    = "iam:PassRole"
        Resource  = [aws_iam_role.ecs_task_execution_role.arn, aws_iam_role.ecs_task_role.arn]
        Condition = { StringEquals = { "iam:PassedToService" = "ecs-tasks.amazonaws.com" } }
      }
    ]
  })
}
