variable "name" {
  type = string
}
variable "vpc_id" {
  type = string
}
variable "private_subnet_ids" {
  type = list(string)
}
variable "queue_url" {
  type = string
}
variable "queue_arn" {
  type = string
}
variable "raw_bucket_name" {
  type = string
}
variable "kms_key_arn" {
  type = string
}
variable "api_source_dir" {
  type = string
}
variable "processor_source_dir" {
  type = string
}
variable "tags" {
  type = map(string)
  default = {

  }
}
