variable "prefix" { type = string }

variable "vpc_id" {
  type = string
}

variable "app_port" {
  type = string
}

variable "gateway_prefix_lists" { type = map(string) }

variable "listener_port" {
  type = number
}

variable "origin_prefix_list_id" {
  type = string
}
