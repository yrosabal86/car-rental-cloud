resource "azurerm_virtual_network" "this" {
  name                = "${var.name}-vnet"
  location            = var.location
  resource_group_name = var.resource_group_name
  address_space       = [var.vnet_cidr]
  tags                = var.tags
}

# Subred publica: aqui vive la maquina con la web
resource "azurerm_subnet" "public" {
  name                 = "publica"
  resource_group_name  = var.resource_group_name
  virtual_network_name = azurerm_virtual_network.this.name
  address_prefixes     = [var.public_subnet_cidr]
}

# Subred privada: sin salida a Internet. Reservada para una futura base de datos gestionada.
resource "azurerm_subnet" "private" {
  name                            = "privada"
  resource_group_name             = var.resource_group_name
  virtual_network_name            = azurerm_virtual_network.this.name
  address_prefixes                = [var.private_subnet_cidr]
  default_outbound_access_enabled = false
}

# Tabla de rutas publica: el trafico a Internet sale por Internet
resource "azurerm_route_table" "public" {
  name                = "${var.name}-rt-publica"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  route {
    name           = "salida-internet"
    address_prefix = "0.0.0.0/0"
    next_hop_type  = "Internet"
  }
}

# Tabla de rutas privada: el trafico a Internet se descarta (next hop None)
resource "azurerm_route_table" "private" {
  name                = "${var.name}-rt-privada"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  route {
    name           = "sin-salida"
    address_prefix = "0.0.0.0/0"
    next_hop_type  = "None"
  }
}

resource "azurerm_subnet_route_table_association" "public" {
  subnet_id      = azurerm_subnet.public.id
  route_table_id = azurerm_route_table.public.id
}

resource "azurerm_subnet_route_table_association" "private" {
  subnet_id      = azurerm_subnet.private.id
  route_table_id = azurerm_route_table.private.id
}

# Grupo de seguridad con reglas INLINE (a proposito): asi Terraform detecta como drift
# cualquier regla anadida a mano desde el portal, que es lo que pide el experimento.
# Azure ya incluye por defecto: denegar todo el trafico entrante no declarado y permitir la salida.
resource "azurerm_network_security_group" "web" {
  name                = "${var.name}-web-nsg"
  location            = var.location
  resource_group_name = var.resource_group_name
  tags                = var.tags

  security_rule {
    name                       = "http-aplicacion"
    priority                   = 100
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "80"
    source_address_prefix      = var.web_source_address
    destination_address_prefix = "*"
  }

  security_rule {
    name                       = "ssh-administrador"
    priority                   = 110
    direction                  = "Inbound"
    access                     = "Allow"
    protocol                   = "Tcp"
    source_port_range          = "*"
    destination_port_range     = "22"
    source_address_prefix      = var.admin_cidr
    destination_address_prefix = "*"
  }
}

resource "azurerm_subnet_network_security_group_association" "public" {
  subnet_id                 = azurerm_subnet.public.id
  network_security_group_id = azurerm_network_security_group.web.id
}
