variable "app_port" {
  type    = string
  default = "8080"
}

variable "image_tag" {
  description = "Immutable image tag published from a GitHub Actions build"
  type        = string
}
