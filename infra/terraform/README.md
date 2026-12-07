# Hito 3 — Infraestructura como Código (Terraform) y Reconciler Pattern

Despliegue en **AWS** de la aplicación Car Rental (Hito 2) con Terraform: red, cómputo y persistencia, estado remoto con bloqueo, experimento de *drift* y *teardown*.

## 1. Qué se crea

| Capa | Recurso | Detalle |
|---|---|---|
| Red | VPC `10.0.0.0/16`, subred pública y subred privada, Internet Gateway, 2 tablas de rutas | La privada no tiene salida a Internet (reservada para datos) |
| Red | Security Group `car-rental-web-sg` | HTTP 80 público; SSH 22 **solo desde mi IP** (`admin_cidr`); 8001, 8002 y 5432 **no** se exponen |
| Cómputo | 1 × EC2 Ubuntu 24.04 (`t3.small`) | IMDSv2 obligatorio, disco raíz cifrado, arranca la app con Docker Compose |
| Persistencia | 1 × volumen EBS gp3 cifrado (10 GB) | Montado en `/mnt/data`; ahí guarda PostgreSQL sus datos |
| Estado | Bucket S3 con versionado y cifrado | Bloqueo nativo con `use_lockfile` |

```
infra/terraform/
├── providers.tf   main.tf   variables.tf   outputs.tf
├── backend.hcl.example   terraform.tfvars.example
├── bootstrap/     (crea el bucket del estado, una sola vez)
└── modules/ network/  storage/  compute/
```

## 2. Secretos y credenciales
- Las contraseñas (`postgres_password`, `jwt_secret`, `internal_api_key`) son variables `sensitive` **sin valor por defecto**.
- Sus valores van en `terraform.tfvars`, que está en `.gitignore` (igual que `*.tfstate` y `backend.hcl`).
- Las credenciales de AWS no están en el código: se usan las del AWS CLI (`aws configure` o `aws sso login`).
- Limitación conocida: los secretos viajan en el `user_data` de la instancia. El estado está cifrado en S3, pero una mejora futura sería AWS SSM Parameter Store / Secrets Manager.

## 3. Cómo reproducirlo

```bash
# 0) Requisitos: Terraform >= 1.10, AWS CLI con credenciales, clave SSH
aws sts get-caller-identity

# 1) Bucket del estado remoto (una sola vez)
cd infra/terraform/bootstrap
terraform init && terraform apply
# anota el nombre del bucket

# 2) Configurar backend y variables
cd ..
cp backend.hcl.example backend.hcl            # poner el bucket
cp terraform.tfvars.example terraform.tfvars  # poner IP, clave SSH, repo y secretos

# 3) Desplegar
terraform init -backend-config=backend.hcl
terraform fmt -recursive && terraform validate
terraform plan -out tfplan
terraform apply tfplan
```

Tras el `apply`, esperar 3-6 minutos y abrir `app_url`. Si algo falla: `ssh ubuntu@<ip>` y `sudo tail -f /var/log/user-data.log`.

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
(PEGAR AQUÍ la salida de terraform apply y terraform output)
```
**Captura:** ![Estado deseado](../../docs/hito3/img/01-apply.png)
**Captura (SG original en la consola AWS):** ![SG original](../../docs/hito3/img/02-sg-original.png)

### 4.2 Inducción de drift (a mano, en la consola web)
En la consola de AWS → EC2 → Security Groups → `car-rental-web-sg` → *Edit inbound rules* → añadir:
`Custom TCP · puerto 8080 · origen 0.0.0.0/0` y guardar.

**Captura:** ![Drift](../../docs/hito3/img/03-drift-consola.png)

### 4.3 Fase de observación
```bash
terraform plan
```
Terraform refresca el estado real y detecta que el grupo de seguridad ya no coincide con el código. Debe aparecer algo como `~ resource "aws_security_group" "web"` con un bloque `- ingress { ... from_port = 8080 ... }` (la regla manual se eliminaría).

**Traza:**
```text
(PEGAR AQUÍ la salida de terraform plan)
```
**Captura:** ![Plan con drift](../../docs/hito3/img/04-plan-drift.png)

### 4.4 Fase de reconciliación
```bash
terraform apply
```
**Traza:**
```text
(PEGAR AQUÍ la salida de terraform apply)
```
Comprobación: volver a la consola y ver que la regla del 8080 ha desaparecido; `terraform plan` ahora dice `No changes`.

**Captura:** ![Reconciliado](../../docs/hito3/img/05-apply-reconcilia.png)

---

## 5. Teardown (evitar costes)
```bash
terraform destroy
```
**Traza:**
```text
(PEGAR AQUÍ la salida final: "Destroy complete! Resources: N destroyed.")
```
**Captura de la consola AWS sin la instancia, el volumen ni la VPC:** ![Destroy](../../docs/hito3/img/06-destroy.png)

Comprobación extra por CLI:
```bash
aws ec2 describe-instances --filters "Name=tag:Proyecto,Values=car-rental-cloud" "Name=instance-state-name,Values=running,pending,stopped" --query "Reservations[].Instances[].InstanceId"
aws ec2 describe-volumes --filters "Name=tag:Proyecto,Values=car-rental-cloud" --query "Volumes[].VolumeId"
```
Ambas deben devolver `[]`. El bucket de estado se conserva (coste de céntimos); si quieres eliminarlo, vacíalo y ejecuta `terraform destroy` en `bootstrap/`.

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
