# Disco en bloque para /datos/pgdata (cifrado en reposo por defecto en Azure)
resource "azurerm_managed_disk" "data" {
  name                 = "${var.name}-disco-datos"
  location             = var.location
  resource_group_name  = var.resource_group_name
  storage_account_type = "StandardSSD_LRS"
  create_option        = "Empty"
  disk_size_gb         = var.size_gb
  tags                 = var.tags
}
