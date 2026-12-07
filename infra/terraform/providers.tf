terraform {
  required_version = ">= 1.10.0" # 1.10 introduce el bloqueo de estado nativo en S3 (use_lockfile)

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 5.0"
    }
  }

  # Backend remoto en S3. Los valores (bucket, key, region...) NO van aqui:
  # se pasan con `terraform init -backend-config=backend.hcl` (ver backend.hcl.example).
  backend "s3" {}
}

provider "aws" {
  region = var.aws_region

  # Etiquetas que se aplican automaticamente a TODOS los recursos
  default_tags {
    tags = {
      Proyecto   = "car-rental-cloud"
      Hito       = "3"
      GestionPor = "terraform"
    }
  }
}
