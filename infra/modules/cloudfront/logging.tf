variable "log_retention_days" { type = number }

# CloudFront standard logging v2 uses the CloudWatch delivery API in us-east-1.
resource "aws_cloudwatch_log_group" "edge" {
  region            = "us-east-1"
  name              = "/aws/vendedlogs/cloudfront/${var.prefix}"
  retention_in_days = var.log_retention_days
}

resource "aws_cloudwatch_log_delivery_source" "edge" {
  region       = "us-east-1"
  name         = "${var.prefix}-edge"
  resource_arn = aws_cloudfront_distribution.main.arn
  log_type     = "ACCESS_LOGS"
}

resource "aws_cloudwatch_log_delivery_destination" "edge" {
  region        = "us-east-1"
  name          = "${var.prefix}-edge"
  output_format = "json"

  delivery_destination_configuration {
    destination_resource_arn = aws_cloudwatch_log_group.edge.arn
  }
}

resource "aws_cloudwatch_log_delivery" "edge" {
  region                   = "us-east-1"
  delivery_source_name     = aws_cloudwatch_log_delivery_source.edge.name
  delivery_destination_arn = aws_cloudwatch_log_delivery_destination.edge.arn

  # Omit client IPs, short codes, query strings, referrers and cookies.
  record_fields = ["date", "time", "cs-method", "sc-status", "time-taken", "x-edge-result-type"]
}
