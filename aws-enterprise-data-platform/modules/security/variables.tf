variable "name" {
  type = string
}
variable "alert_email" {
  type    = string
  default = null
}
variable "tags" {
  type = map(string)
  default = {

  }
}
