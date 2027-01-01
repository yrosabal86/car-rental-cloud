locals {
  tags = {
    Proyecto   = "car-rental-cloud"
    Hito       = "3"
    GestionPor = "terraform"
  }
}

# Grupo de recursos: contenedor de todo lo del hito (borrarlo borra todo)
resource "azurerm_resource_group" "this" {
  name     = "rg-${var.project_name}-hito3"
  location = var.location
  tags     = local.tags
}

# Capa de RED: red virtual, subredes, rutas y grupo de seguridad
module "network" {
  source = "./modules/network"

  name                = var.project_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  vnet_cidr           = var.vnet_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
  admin_cidr          = var.admin_cidr
  web_source_address  = var.web_source_address
  tags                = local.tags
}

# Capa de PERSISTENCIA: disco gestionado (cifrado por defecto) para PostgreSQL
module "storage" {
  source = "./modules/storage"

  name                = var.project_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  size_gb             = var.data_disk_size_gb
  tags                = local.tags
}

# Capa de COMPUTO: maquina virtual que ejecuta la aplicacion con Docker Compose
module "compute" {
  source = "./modules/compute"

  name                = var.project_name
  location            = azurerm_resource_group.this.location
  resource_group_name = azurerm_resource_group.this.name
  vm_size             = var.vm_size
  subnet_id           = module.network.public_subnet_id
  ssh_public_key      = var.ssh_public_key
  data_disk_id        = module.storage.disk_id
  repo_url            = var.repo_url
  repo_branch         = var.repo_branch
  tags                = local.tags

  postgres_password = var.postgres_password
  jwt_secret        = var.jwt_secret
  internal_api_key  = var.internal_api_key
  admin_password    = var.admin_password
}
