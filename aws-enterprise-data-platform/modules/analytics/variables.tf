variable "name" {
  type = string
}
variable "raw_bucket_name" {
  type = string
}
variable "athena_results_bucket_name" {
  type = string
}
variable "kms_key_arn" {
  type = string
}
variable "tags" {
  type = map(string)
  default = {

  }
}
