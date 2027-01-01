# Permisos de GitHub Actions (minimo privilegio). La identidad se crea en bootstrap/.
data "azurerm_user_assigned_identity" "github" {
  name                = "id-${var.project_name}-github"
  resource_group_name = "rg-${var.project_name}-tfstate"
}

# Lectura del grupo de recursos: suficiente para terraform plan
resource "azurerm_role_assignment" "github_lectura" {
  scope                = azurerm_resource_group.this.id
  role_definition_name = "Reader"
  principal_id         = data.azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}

# Rol a medida: solo ejecutar comandos en la maquina (despliegue sin abrir SSH)
resource "azurerm_role_definition" "despliegue" {
  name  = "${var.project_name}-run-command"
  scope = azurerm_resource_group.this.id

  permissions {
    actions = [
      "Microsoft.Compute/virtualMachines/read",
      "Microsoft.Compute/virtualMachines/runCommand/action",
    ]
  }

  assignable_scopes = [azurerm_resource_group.this.id]
}

resource "azurerm_role_assignment" "github_despliegue" {
  scope              = module.compute.vm_id
  role_definition_id = azurerm_role_definition.despliegue.role_definition_resource_id
  principal_id       = data.azurerm_user_assigned_identity.github.principal_id
  principal_type     = "ServicePrincipal"
}
