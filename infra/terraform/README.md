# Hito 3 — Infraestructura como Código (Terraform) y Reconciler Pattern

Despliegue en **Microsoft Azure** (suscripción *Azure for Students*) de la aplicación Car Rental (Hito 2) con Terraform: red, cómputo y persistencia, estado remoto con bloqueo, experimento de *drift* y *teardown*.

## 1. Qué se crea

| Capa | Recurso | Detalle |
|---|---|---|
| Red | Red virtual `10.0.0.0/16`, subred pública y subred privada, 2 tablas de rutas | La privada no tiene salida a Internet (ruta `0.0.0.0/0` a `None`) |
| Red | Grupo de seguridad `car-rental-web-nsg` | HTTP 80 público; SSH 22 **solo desde mi IP** (`admin_cidr`); el resto, denegado por defecto (8001, 8002 y 5432 **no** se exponen) |
| Cómputo | 1 × máquina virtual Ubuntu 24.04 (`Standard_B2s`) | Solo acceso SSH por clave (sin contraseña); arranca la app con Docker Compose |
| Persistencia | 1 × disco gestionado (16 GB, cifrado en reposo) | Montado en `/datos`; ahí guarda PostgreSQL sus datos |
| Estado | Cuenta de almacenamiento con contenedor privado y versionado | Bloqueo automático (lease del blob) |

Todo vive en el grupo de recursos `rg-car-rental-hito3`, de modo que destruirlo no deja nada atrás.

```
infra/terraform/
├── providers.tf   main.tf   variables.tf   outputs.tf
├── backend.hcl.example   terraform.tfvars.example
├── bootstrap/     (crea el almacén del estado, una sola vez)
└── modules/ network/  storage/  compute/
```

## 2. Secretos y credenciales
- Las contraseñas (`postgres_password`, `jwt_secret`, `internal_api_key`) son variables `sensitive` **sin valor por defecto**.
- Sus valores van en `terraform.tfvars`, que está en `.gitignore` (igual que `*.tfstate` y `backend.hcl`).
- No hay credenciales de Azure en el código: Terraform usa la sesión de Azure CLI (`az login`).
- Limitación conocida: los secretos viajan en el `custom_data` de la máquina. El estado está en un contenedor privado, pero una mejora futura sería Azure Key Vault.

## 3. Cómo reproducirlo

```bash
# 0) Requisitos: Terraform >= 1.6, Azure CLI, clave SSH RSA
az login
az account show --query id -o tsv      # ID de la suscripcion

# 1) Almacén del estado remoto (una sola vez)
cd infra/terraform/bootstrap
cp terraform.tfvars.example terraform.tfvars   # poner subscription_id y region
terraform init && terraform apply
# anota resource_group_name, storage_account_name y container_name

# 2) Configurar backend y variables
cd ..
cp backend.hcl.example backend.hcl            # poner los valores del paso 1
cp terraform.tfvars.example terraform.tfvars  # poner suscripcion, IP, clave SSH, repo y secretos

# 3) Desplegar
terraform init -backend-config=backend.hcl
terraform fmt -recursive && terraform validate
terraform plan -out tfplan
terraform apply tfplan
```

Tras el `apply`, esperar 4-8 minutos y abrir `app_url`. Si algo falla: `ssh azureuser@<ip>` y `sudo tail -f /var/log/user-data.log`.

---

## 4. Experimento del Reconciler Pattern

> **Idea:** Terraform compara tres cosas: lo que *declaro* (código), lo que *recuerda* (estado) y lo que *existe* (nube). Si no coinciden, `plan` lo detecta y `apply` lo corrige.

### 4.1 Estado deseado
```bash
terraform apply tfplan
terraform output
```
**Traza:**
```text
Apply complete! Resources: 2 added, 0 changed, 0 destroyed.

Outputs:

app_url = "http://158.158.46.109"
data_disk_id = "/subscriptions/02511a7a-f326-4d2d-b879-c6430cd0f57d/resourceGroups/rg-car-rental-hito3/providers/Microsoft.Compute/disks/car-rental-disco-datos"
nsg_name = "car-rental-web-nsg"
public_ip = "158.158.46.109"
resource_group = "rg-car-rental-hito3"
ssh_command = "ssh azureuser@158.158.46.109"
```
**Captura (`apply` y `output`):**

![Estado deseado](../../docs/hito3/img/01-apply.png)

**Captura (aplicación funcionando en `http://158.158.46.109`):**

![App](../../docs/hito3/img/00-app-funcionando.png)

**Captura (reglas originales del NSG en el portal: solo `http-aplicacion` y `ssh-administrador`):**

![NSG original](../../docs/hito3/img/02-nsg-original.png)

### 4.2 Inducción de drift (a mano, en el portal web)
En el portal de Azure → *Grupos de seguridad de red* → `car-rental-web-nsg` → *Reglas de seguridad de entrada* → **Agregar**:
`Origen: Any · Puerto de destino: 8080 · Protocolo: TCP · Acción: Permitir · Prioridad: 200 · Nombre: drift-manual` y guardar.

**Captura (aparece la regla manual `drift-manual`, prioridad 200, puerto 8080):**

![Drift](../../docs/hito3/img/03-drift-portal.png)

### 4.3 Fase de observación
```bash
terraform plan
```
Terraform refresca el estado real y detecta que el grupo de seguridad ya no coincide con el código. Debe aparecer `~ resource "azurerm_network_security_group" "web"` con la regla `drift-manual` marcada para eliminarse (`-`).

**Traza:**
```text
# Extracto: la regla creada a mano se marca con "-" (se eliminaría)
- {
    - access                                 = "Allow"
    - destination_port_range                 = "8080"
    - direction                              = "Inbound"
    - name                                   = "drift-manual"
    - priority                               = 200
    - protocol                               = "Tcp"
    - source_address_prefix                  = "*"
    - source_port_range                      = "*"
    ...
  },
```
**Captura:**

![Plan con drift](../../docs/hito3/img/04-plan-drift.png)

### 4.4 Fase de reconciliación
```bash
terraform apply
```
**Traza:**
```text
(PEGAR AQUÍ la salida de terraform apply)
```
Comprobación: en el portal la regla `drift-manual` ha desaparecido y `terraform plan` ahora dice `No changes`.

**Traza (`terraform plan` tras reconciliar):**
```text
No changes. Your infrastructure matches the configuration.

Terraform has compared your real infrastructure against your configuration and found no differences, so no changes are needed.
```
**Captura (infraestructura de nuevo igual al código):**

![Reconciliado](../../docs/hito3/img/05-apply-reconcilia.png)

---

## 5. Teardown (evitar costes)
```bash
terraform destroy
```
**Traza:**
```text
Plan: 0 to add, 0 to change, 15 to destroy.
...
azurerm_resource_group.this: Destruction complete after 21s
Releasing state lock. This may take a few moments...

Destroy complete! Resources: 15 destroyed.
```
**Captura del plan de destrucción (15 recursos):**

![Plan de destrucción](../../docs/hito3/img/06-destroy1.png)

**Captura de `Destroy complete! Resources: 15 destroyed.`:**

![Destroy completo](../../docs/hito3/img/06-destroy2.png)

**Captura de la comprobación por CLI (`az group exists` devuelve `false`):**

![Grupo de recursos inexistente](../../docs/hito3/img/06-destroy3.png)

Comprobación extra por CLI:
```bash
az group exists --name rg-car-rental-hito3
az resource list --resource-group rg-car-rental-hito3 --output table
```
`az group exists` devolvió `false`: el grupo de recursos ya no existe. El almacén del estado (`rg-car-rental-tfstate`) se conserva (céntimos); para eliminarlo: `az group delete --name rg-car-rental-tfstate`.

## 6. Cumplimiento del enunciado
| Requisito | Dónde |
|---|---|
| Ficheros estándar `main/variables/outputs/providers.tf` | `infra/terraform/` |
| Red con mínimo privilegio | `modules/network` |
| Cómputo para contenedores | `modules/compute` |
| Persistencia en bloque | `modules/storage` |
| Backend remoto con bloqueo | `providers.tf`, `bootstrap/`, `backend.hcl.example` |
| Secretos aislados y `.tfvars` fuera de Git | `variables.tf` (`sensitive`), `.gitignore` |
| Experimento Reconciler | sección 4 |
| Teardown | sección 5 |
