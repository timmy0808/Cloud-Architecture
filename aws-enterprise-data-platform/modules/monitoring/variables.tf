variable "name" {
  type = string
}
variable "queue_name" {
  type = string
}
variable "dlq_name" {
  type = string
}
variable "api_function_name" {
  type = string
}
variable "processor_function_name" {
  type = string
}
variable "alerts_topic_arn" {
  type = string
}
variable "tags" {
  type = map(string)
  default = {

  }
}
