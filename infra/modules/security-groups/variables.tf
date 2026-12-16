variable "prefix" { type = string }

variable "vpc_id" {
  type = string
}

variable "app_port" {
  type = string
}

variable "gateway_prefix_lists" { type = map(string) }
