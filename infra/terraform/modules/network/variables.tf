variable "name" {
  type = string
}

variable "vpc_cidr" {
  type = string
}

variable "public_subnet_cidr" {
  type = string
}

variable "private_subnet_cidr" {
  type = string
}

variable "admin_cidr" {
  type = string
}

variable "web_allowed_cidrs" {
  type = list(string)
}
