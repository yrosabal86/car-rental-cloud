# Se ejecuta UNA sola vez, con estado local, para crear el almacen del estado remoto.
resource "azurerm_resource_group" "state" {
  name     = "rg-${var.project_name}-tfstate"
  location = var.location
}

# El nombre de una cuenta de almacenamiento debe ser unico en todo Azure: se deriva de la suscripcion
resource "azurerm_storage_account" "state" {
  name                            = "tfstate${substr(replace(var.subscription_id, "-", ""), 0, 12)}"
  resource_group_name             = azurerm_resource_group.state.name
  location                        = azurerm_resource_group.state.location
  account_tier                    = "Standard"
  account_replication_type        = "LRS"
  min_tls_version                 = "TLS1_2"
  allow_nested_items_to_be_public = false

  # Versionado: permite recuperar un estado anterior si algo se corrompe
  blob_properties {
    versioning_enabled = true
  }
}

resource "azurerm_storage_container" "state" {
  name                  = "tfstate"
  storage_account_id    = azurerm_storage_account.state.id
  container_access_type = "private"
}
