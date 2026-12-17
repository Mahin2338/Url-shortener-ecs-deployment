data "aws_caller_identity" "current" {}

locals {
  github_provider = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:oidc-provider/token.actions.githubusercontent.com"
}

resource "aws_iam_role" "plan" {
  for_each   = toset(["dev", "prod"])
  name       = "url-shortener-${each.key}-plan"
  depends_on = [aws_iam_openid_connect_provider.github]
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRoleWithWebIdentity"
      Principal = { Federated = local.github_provider }
      Condition = {
        StringEquals = {
          "token.actions.githubusercontent.com:aud"           = "sts.amazonaws.com"
          "token.actions.githubusercontent.com:sub"           = "repo:Mahin2338/Url-shortener-ecs-deployment:environment:plan-${each.key}"
          "token.actions.githubusercontent.com:ref"           = "refs/heads/main"
          "token.actions.githubusercontent.com:repository_id" = "1147229100"
        }
      }
    }]
  })
}

resource "aws_iam_role_policy" "plan" {
  for_each = aws_iam_role.plan
  name     = "read-saved-state"
  role     = each.value.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = aws_s3_bucket.state.arn
      },
      {
        Effect   = "Allow"
        Action   = "s3:GetObject"
        Resource = "${aws_s3_bucket.state.arn}/url-shortener/envs/${each.key}/terraform.tfstate"
      },
      {
        Effect   = "Allow"
        Action   = "kms:Decrypt"
        Resource = aws_kms_key.state.arn
        Condition = {
          StringEquals = {
            "kms:ViaService"                   = "s3.eu-west-2.amazonaws.com"
            "kms:EncryptionContext:aws:s3:arn" = "${aws_s3_bucket.state.arn}/url-shortener/envs/${each.key}/terraform.tfstate"
          }
        }
      },
      {
        Effect   = "Allow"
        Action   = ["iam:ListOpenIDConnectProviders", "ec2:DescribeAvailabilityZones", "ec2:DescribeManagedPrefixLists", "ec2:GetManagedPrefixListEntries"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = "iam:GetOpenIDConnectProvider"
        Resource = local.github_provider
      }
    ]
  })
}

output "plan_role_arns" {
  value = { for env, role in aws_iam_role.plan : env => role.arn }
}
