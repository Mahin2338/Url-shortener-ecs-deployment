variable "prefix" { type = string }
variable "alb_arn" { type = string }
variable "alb_dns" { type = string }
variable "listener_port" { type = number }
variable "allowed_ipv4" {
  type = string
}

resource "aws_cloudfront_vpc_origin" "main" {
  vpc_origin_endpoint_config {
    name                   = var.prefix
    arn                    = var.alb_arn
    http_port              = var.listener_port
    https_port             = 443
    origin_protocol_policy = "http-only"

    origin_ssl_protocols {
      items    = ["TLSv1.2"]
      quantity = 1
    }
  }
}

# The ALB sees CloudFront addresses, so enforce the demo allowlist at the edge.
resource "aws_cloudfront_function" "main" {
  name    = "${var.prefix}-access"
  runtime = "cloudfront-js-2.0"
  publish = true
  code    = <<-JS
    function handler(event) {%{if var.allowed_ipv4 != null}
      if (event.viewer.ip !== ${jsonencode(var.allowed_ipv4)}) {
        return {statusCode: 403, statusDescription: 'Forbidden'};
      }%{endif}
      if (['GET', 'HEAD', 'POST', 'OPTIONS'].indexOf(event.request.method) < 0) {
        return {statusCode: 405, statusDescription: 'Method Not Allowed'};
      }
      return event.request;
    }
  JS
}

resource "aws_cloudfront_distribution" "main" {
  web_acl_id      = aws_wafv2_web_acl.edge.arn
  enabled         = true
  comment         = var.prefix
  is_ipv6_enabled = false
  price_class     = "PriceClass_100"

  origin {
    domain_name = var.alb_dns
    origin_id   = var.prefix

    vpc_origin_config {
      vpc_origin_id = aws_cloudfront_vpc_origin.main.id
    }
  }

  default_cache_behavior {
    target_origin_id       = var.prefix
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["GET", "HEAD", "OPTIONS", "PUT", "POST", "PATCH", "DELETE"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    # AWS managed CachingDisabled and SecurityHeadersPolicy.
    cache_policy_id            = "4135ea2d-6df8-44a3-9df3-4b5a84be39ad"
    response_headers_policy_id = "67f7725c-6f97-4210-82d7-5512b31e9d03"

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.main.arn
    }
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = true
  }
}

output "app_url" { value = "https://${aws_cloudfront_distribution.main.domain_name}" }
