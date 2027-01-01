# Identidad de GitHub Actions: federada con OIDC, sin contrasenas. Sobrevive al destroy del proyecto.
resource "azurerm_user_assigned_identity" "github" {
  name                = "id-${var.project_name}-github"
  resource_group_name = azurerm_resource_group.state.name
  location            = azurerm_resource_group.state.location
}

# Solo la rama main de este repositorio puede usar la identidad
resource "azurerm_federated_identity_credential" "main" {
  name                = "github-main"
  resource_group_name = azurerm_resource_group.state.name
  parent_id           = azurerm_user_assigned_identity.github.id
  issuer              = "https://token.actions.githubusercontent.com"
  audience            = ["api://AzureADTokenExchange"]
  subject             = "repo:yrosabal86@271864750/car-rental-cloud@1411688795:ref:refs/heads/main"
}

# Leer y bloquear el estado remoto
resource "azurerm_role_assignment" "estado" {
  scope                = azurerm_storage_account.state.id
  role_definition_name = "Storage Blob Data Contributor"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}

# Que terraform plan pueda consultar la propia identidad
resource "azurerm_role_assignment" "identidad" {
  scope                = azurerm_user_assigned_identity.github.id
  role_definition_name = "Reader"
  principal_id         = azurerm_user_assigned_identity.github.principal_id
  principal_type       = "ServicePrincipal"
}

output "github_client_id" {
  value = azurerm_user_assigned_identity.github.client_id
}

output "tenant_id" {
  value = azurerm_user_assigned_identity.github.tenant_id
}
