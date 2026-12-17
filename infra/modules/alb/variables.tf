variable "prefix" { type = string }

variable "alb_sg_id" {
  type = string
}

variable "vpc_id" {
  type = string
}

variable "listener_port" {
  type = number
}

variable "private_subnet_ids" {
  type = list(string)
}
