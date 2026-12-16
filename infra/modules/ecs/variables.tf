variable "prefix" {
  type = string
}

variable "container_image" {
  type = string
}

variable "dynamodb_table_name" {
  type = string
}

variable "private_subnet_ids" {
  type = list(string)
}

variable "ecs_sg_id" {
  type = list(string)
}

variable "ecs_target_group_arn" {
  type = string
}

variable "dynamodb_table_arn" {
  type = string
}

variable "desired_count" { type = number }
variable "log_retention_days" { type = number }
variable "repository_arn" { type = string }
