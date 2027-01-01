terraform {
  required_version = ">= 1.6.0"

  required_providers {
    azurerm = {
      source  = "hashicorp/azurerm"
      version = "~> 4.0"
    }
  }

  # Backend remoto en Azure Blob Storage (el bloqueo del estado es automatico: lease del blob).
  # Los valores NO van aqui: se pasan con `terraform init -backend-config=backend.hcl`.
  backend "azurerm" {}
}

provider "azurerm" {
  features {}

  # El CD tiene permisos minimos y no puede registrar proveedores en la suscripcion
  resource_provider_registrations = "none"

  subscription_id = var.subscription_id
}
