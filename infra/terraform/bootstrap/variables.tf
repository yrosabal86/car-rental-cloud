variable "subscription_id" {
  description = "ID de tu suscripcion de Azure"
  type        = string
}

variable "location" {
  description = "Region de Azure permitida en tu suscripcion"
  type        = string
  default     = "spaincentral"
}

variable "project_name" {
  type    = string
  default = "car-rental"
}
