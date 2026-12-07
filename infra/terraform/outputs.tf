output "app_url" {
  description = "URL de la aplicacion (tarda 3-6 min tras el apply en estar lista)"
  value       = "http://${module.compute.public_ip}"
}

output "public_ip" {
  description = "IP publica de la instancia"
  value       = module.compute.public_ip
}

output "ssh_command" {
  description = "Comando para entrar por SSH"
  value       = "ssh ubuntu@${module.compute.public_ip}"
}

output "vpc_id" {
  description = "ID de la VPC"
  value       = module.network.vpc_id
}

output "security_group_id" {
  description = "ID del grupo de seguridad web (el que se modifica en el experimento de drift)"
  value       = module.network.web_security_group_id
}

output "data_volume_id" {
  description = "ID del volumen EBS de datos"
  value       = module.storage.volume_id
}
