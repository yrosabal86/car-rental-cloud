output "app_url" {
  description = "URL de la aplicacion (tarda 4-8 min tras el apply en estar lista)"
  value       = "http://${module.compute.public_ip}"
}

output "public_ip" {
  description = "IP publica de la maquina"
  value       = module.compute.public_ip
}

output "ssh_command" {
  description = "Comando para entrar por SSH"
  value       = "ssh azureuser@${module.compute.public_ip}"
}

output "resource_group" {
  description = "Grupo de recursos del hito"
  value       = azurerm_resource_group.this.name
}

output "nsg_name" {
  description = "Grupo de seguridad de red (el que se modifica en el experimento de drift)"
  value       = module.network.nsg_name
}

output "data_disk_id" {
  description = "ID del disco de datos"
  value       = module.storage.disk_id
}
