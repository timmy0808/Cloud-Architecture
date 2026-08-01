variable "aws_region" {
  type    = string
  default = "us-west-2"
}
variable "project_name" {
  type    = string
  default = "enterprise-data-platform"
}
variable "environment" {
  type    = string
  default = "dev"
}
variable "vpc_cidr" {
  type    = string
  default = "10.40.0.0/16"
}
variable "single_nat_gateway" {
  type    = bool
  default = true
}
variable "alert_email" {
  type    = string
  default = null
}
variable "db_instance_class" {
  type    = string
  default = "db.t4g.micro"
}
