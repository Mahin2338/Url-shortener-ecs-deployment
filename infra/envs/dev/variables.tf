variable "app_port" {
  type    = string
  default = "8080"
}

variable "image_tag" {
  description = "Immutable image tag published from a GitHub Actions build"
  type        = string
}

variable "allowed_ipv4" {
  type        = string
  description = "Public IPv4 address allowed to access the dev CloudFront distribution."
  validation {
    condition     = can(cidrnetmask("${var.allowed_ipv4}/32"))
    error_message = "Provide one IPv4 address without a CIDR suffix."
  }
}

variable "enable_github" {
  type    = bool
  default = true
}
