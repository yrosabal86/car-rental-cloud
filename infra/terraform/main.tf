# Capa de RED: VPC, subredes, rutas y grupo de seguridad
module "network" {
  source = "./modules/network"

  name                = var.project_name
  vpc_cidr            = var.vpc_cidr
  public_subnet_cidr  = var.public_subnet_cidr
  private_subnet_cidr = var.private_subnet_cidr
  admin_cidr          = var.admin_cidr
  web_allowed_cidrs   = var.web_allowed_cidrs
}

# Capa de PERSISTENCIA: volumen EBS cifrado para los datos de PostgreSQL
module "storage" {
  source = "./modules/storage"

  name              = var.project_name
  availability_zone = module.network.availability_zone
  size_gb           = var.data_volume_size_gb
}

# Capa de COMPUTO: instancia EC2 que ejecuta la aplicacion con Docker Compose
module "compute" {
  source = "./modules/compute"

  name              = var.project_name
  instance_type     = var.instance_type
  subnet_id         = module.network.public_subnet_id
  security_group_id = module.network.web_security_group_id
  ssh_public_key    = var.ssh_public_key
  data_volume_id    = module.storage.volume_id
  repo_url          = var.repo_url
  repo_branch       = var.repo_branch

  postgres_password = var.postgres_password
  jwt_secret        = var.jwt_secret
  internal_api_key  = var.internal_api_key
}
