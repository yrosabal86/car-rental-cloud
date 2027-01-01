# ---------- General ----------
variable "subscription_id" {
  description = "ID de tu suscripcion de Azure (az account show --query id -o tsv)"
  type        = string
}

variable "location" {
  description = "Region de Azure. Azure for Students limita las regiones permitidas."
  type        = string
  default     = "spaincentral"
}

variable "project_name" {
  description = "Prefijo para nombrar los recursos"
  type        = string
  default     = "car-rental"
}

# ---------- Red ----------
variable "vnet_cidr" {
  description = "Rango de direcciones de la red virtual"
  type        = string
  default     = "10.0.0.0/16"
}

variable "public_subnet_cidr" {
  description = "Rango de la subred publica (servidor web)"
  type        = string
  default     = "10.0.1.0/24"
}

variable "private_subnet_cidr" {
  description = "Rango de la subred privada (reservada para datos, sin salida a Internet)"
  type        = string
  default     = "10.0.2.0/24"
}

variable "admin_cidr" {
  description = "Tu IP publica en formato x.x.x.x/32. Es la UNICA que podra entrar por SSH."
  type        = string

  validation {
    condition     = can(cidrhost(var.admin_cidr, 0)) && var.admin_cidr != "0.0.0.0/0"
    error_message = "admin_cidr debe ser un CIDR valido (x.x.x.x/32) y no puede ser 0.0.0.0/0 (minimo privilegio)."
  }
}

variable "web_source_address" {
  description = "Quien puede acceder a la web por HTTP (puerto 80). '*' = cualquiera."
  type        = string
  default     = "*"
}

# ---------- Computo ----------
variable "vm_size" {
  description = "Tamano de la maquina virtual (Standard_B2s: 2 vCPU y 4 GB)"
  type        = string
  default     = "Standard_B2s"
}

variable "ssh_public_key" {
  description = "Contenido de tu clave PUBLICA SSH RSA (fichero .pub)"
  type        = string
}

variable "repo_url" {
  description = "URL HTTPS de tu repositorio publico con la aplicacion"
  type        = string
}

variable "repo_branch" {
  description = "Rama del repositorio que se despliega en la maquina"
  type        = string
  default     = "main"
}

# ---------- Persistencia ----------
variable "data_disk_size_gb" {
  description = "Tamano del disco donde vive PostgreSQL (GB)"
  type        = number
  default     = 16
}

# ---------- Secretos (NUNCA con valor por defecto, NUNCA en Git) ----------
variable "postgres_password" {
  description = "Contrasena de PostgreSQL (solo letras y numeros, minimo 16)"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{16,}$", var.postgres_password))
    error_message = "Usa solo letras y numeros, minimo 16 caracteres."
  }
}

variable "jwt_secret" {
  description = "Secreto para firmar los JWT (solo letras y numeros, minimo 16)"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{16,}$", var.jwt_secret))
    error_message = "Usa solo letras y numeros, minimo 16 caracteres."
  }
}

variable "internal_api_key" {
  description = "Clave interna entre microservicios (solo letras y numeros, minimo 16)"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{16,}$", var.internal_api_key))
    error_message = "Usa solo letras y numeros, minimo 16 caracteres."
  }
}

variable "admin_password" {
  description = "Contrasena del administrador de la aplicacion (letras y numeros, minimo 16)"
  type        = string
  sensitive   = true

  validation {
    condition     = can(regex("^[A-Za-z0-9]{16,}$", var.admin_password))
    error_message = "Usa solo letras y numeros, minimo 16 caracteres."
  }
}
