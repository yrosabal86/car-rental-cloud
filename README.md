# Car Rental Cloud System — Sistema de Alquiler de Vehículos Cloud Native

Proyecto de la asignatura **Cloud Computing (CC 26-27)** diseñado bajo una arquitectura de microservicios desacoplados, contenerizados e integrados mediante CI/CD.

---

## 1. Arquitectura del Sistema y Evolución (Hito 1 → Hito 2)

En el **Hito 1** se definió la arquitectura lógica del sistema (Frontend React, API Gateway y tres dominios funcionales: Autenticación, Catálogo de Flota y Gestión de Reservas). En el **Hito 2**, esta arquitectura se ha materializado en un entorno **Cloud Native** completo y funcional:

* **Frontend + API Gateway (`frontend`, puerto `5173`)**: Aplicación web SPA desarrollada en **React + Vite**, servida mediante **Nginx no privilegiado** (`nginxinc/nginx-unprivileged:alpine`) que además actúa como *reverse proxy* / API Gateway (`/api/auth/` y `/api/rental/`), evitando problemas de CORS y exponiendo un único punto de entrada.
* **Microservicio de Autenticación (`auth-service`, puerto `8001`)**: Desarrollado en **Python (FastAPI)**. Gestiona el registro de clientes, inicio de sesión, emisión y verificación de tokens **JWT**, control de roles (`customer`, `staff`, `admin`) y bloqueo ante intentos fallidos.
* **Microservicio de Flota, Tarifas y Reservas (`rental-service`, puerto `8002`)**: Desarrollado en **Python (FastAPI)**. Agrupa la gestión de catálogo/flota (`/fleet`, `/pricing`), el motor de reservas (`/reservations`) y el ciclo de alquiler (`/rentals`), comunicándose internamente con `auth-service` mediante clave interna (`INTERNAL_API_KEY`).
* **Capa de Persistencia (`postgres`, puerto `5432`)**: Instancia **PostgreSQL 16 Alpine** bajo el patrón *database-per-service* (`auth_db` y `rental_db` inicializadas automáticamente mediante `infra/postgres/init.sql`).

![Arquitectura Técnica Car Rental Management](Arquitectura.png)

---

## 2. Entregables del Hito 2: Empaquetado Cloud Native, Orquestación e Integración Continua

### 2.1. Dockerfiles de Producción (`auth-service/Dockerfile`, `rental-service/Dockerfile`, `frontend/Dockerfile`)
* **Construcción multietapa (*Multi-stage builds*)**:
  * En los microservicios Python (`python:3.12-slim`), la etapa `builder` instala las dependencias de `requirements.txt` en `/install` y la etapa `runtime` copia únicamente los binarios compilados junto al código fuente (`app/`), reduciendo el tamaño final y eliminando herramientas innecesarias.
  * En el frontend (`node:24-alpine` → `nginxinc/nginx-unprivileged:alpine`), Node compila el bundle estático de Vite (`npm run build`) y la imagen final solo contiene Nginx y los estáticos generados.
* **Principio de mínimo privilegio (*Non-root*)**:
  * Los servicios Python crean y ejecutan el proceso Uvicorn bajo el usuario sin privilegios `appuser` (`UID 10001`).
  * El contenedor `frontend` utiliza `nginxinc/nginx-unprivileged:alpine` escuchando en el puerto no privilegiado `8080`.
* **Optimización de caché y `.dockerignore`**: Se copian primero los ficheros de manifiesto de dependencias (`requirements.txt` y `package*.json`) antes del código fuente para aprovechar la caché de capas de Docker.

### 2.2. Manifiesto de Orquestación Local (`compose.yaml`)
* **Clúster local reproducible**: Orquesta 4 servicios (`frontend`, `auth-service`, `rental-service` y `postgres`) con `healthcheck` y arranque ordenado (`depends_on: condition: service_healthy`).
* **Redes virtuales aisladas**:
  * `app` (`bridge`): Comunica el frontend/gateway con los microservicios.
  * `data` (`bridge`, `internal: true`): Red interna completamente aislada del exterior para el tráfico entre los microservicios y PostgreSQL.
* **Persistencia mediante volúmenes**: Volumen gestionado `pgdata` montado en `/var/lib/postgresql/data` para garantizar la durabilidad de los datos entre reinicios.
* **Variables de entorno (`.env.example`)**: Plantilla de configuración sin credenciales reales.

### 2.3. Integración Continua y Registro de Contenedores (`.github/workflows/ci.yml`)
El pipeline de GitHub Actions se dispara automáticamente ante `push` y `pull_request` sobre la rama `main`:
1. **Linters de código y Dockerfiles**: Ejecuta **Ruff** sobre el código Python (`app/` y `tests/`), **Hadolint** sobre todos los `Dockerfile` y `docker compose -f compose.yaml config` para validar el manifiesto.
2. **Pruebas automatizadas (`pytest`)**: Ejecuta pruebas unitarias y de integración en `auth-service/tests/` y `rental-service/tests/`.
3. **Publicación en GitHub Container Registry (`ghcr.io`)**: En cada `push` a `main`, construye las 3 imágenes de producción y las publica en `ghcr.io/<usuario>/car-rental-<servicio>` etiquetadas con el hash del commit (`sha-<commit>`) y `latest`.

---

## 3. Guía de Ejecución Local

1. **Preparar las variables de entorno**:
   ```bash
   cp .env.example .env
   ```
2. **Levantar todo el sistema con un único comando**:
   ```bash
   docker compose up -d --build
   ```
3. **Comprobar el estado de los contenedores**:
   ```bash
   docker compose ps
   ```
4. **Acceder a la aplicación**:
   * **Frontend Web (React)**: `http://localhost:5173`
   * **Documentación Swagger `auth-service`**: `http://localhost:8001/docs`
   * **Documentación Swagger `rental-service`**: `http://localhost:8002/docs`
   * **Credenciales de administrador por defecto**: revisa `Usuario_Administrador.txt` (`admin@carrental.local` / `Admin1234!`).
5. **Detener el entorno conservando la base de datos**:
   ```bash
   docker compose down
   ```

---

## 4. Hito 3: Infraestructura como Código (Terraform)

La infraestructura en **Microsoft Azure** (red, cómputo, persistencia y estado remoto) se define con Terraform en [`infra/terraform/`](infra/terraform/). La documentación técnica completa está en [`infra/terraform/README.md`](infra/terraform/README.md). A continuación, las evidencias del experimento del patrón *Reconciler* y del *teardown*.

### 4.1 Estado deseado
Tras `terraform apply`, la aplicación queda desplegada en una máquina virtual de Azure y accesible por su IP pública.

![Salida de terraform apply y outputs](docs/hito3/img/01-apply.png)

![Aplicación funcionando](docs/hito3/img/00-app-funcionando.png)

Reglas originales del grupo de seguridad `car-rental-web-nsg` (solo HTTP 80 y SSH desde mi IP):

![NSG original](docs/hito3/img/02-nsg-original.png)

### 4.2 Inducción de drift
Desde el portal de Azure añadí a mano la regla `drift-manual` (TCP 8080, prioridad 200), que no existe en el código.

![Drift en el portal](docs/hito3/img/03-drift-portal.png)

### 4.3 Fase de observación
`terraform plan` detecta la discrepancia: la regla `drift-manual` aparece marcada con `-` (se eliminaría para volver al estado declarado).

![Plan con drift](docs/hito3/img/04-plan-drift.png)

### 4.4 Fase de reconciliación
Tras `terraform apply`, la regla manual desaparece y `terraform plan` confirma que la infraestructura vuelve a coincidir con el código.

![Reconciliado: No changes](docs/hito3/img/05-apply-reconcilia.png)

### 4.5 Verificación de apagado (teardown)
`terraform destroy` elimina los 15 recursos y `az group exists` confirma que el grupo de recursos ya no existe, por lo que no quedan costes activos.

![Plan de destrucción](docs/hito3/img/06-destroy1.png)

![Destroy complete](docs/hito3/img/06-destroy2.png)

![Grupo de recursos inexistente](docs/hito3/img/06-destroy3.png)


## 5. Hito 4: Despliegue Continuo, Reconciliación y Seguridad

### 5.1 Pipeline de despliegue (`.github/workflows/cd.yml`)
El CD se activa automáticamente cuando el CI termina con éxito en `main` (también admite lanzamiento manual). Tiene dos trabajos:

1. **Reconciler (auditoría de drift):** ejecuta `terraform plan -detailed-exitcode` contra el estado remoto. Código 0: continúa. Código 2 (hay drift): se detiene.
2. **Desplegar contenedores:** solo si la auditoría es correcta. La máquina virtual descarga de GHCR las imágenes `sha-<commit>` y recrea los contenedores.

**Estrategia de actualización:** reemplazo inmutable de contenedores por imágenes versionadas. Al haber una sola máquina existe una breve interrupción. Si la nueva versión no supera las comprobaciones, el script intenta volver a la anterior.

![CD en verde](docs/hito4/img/01-cd-verde.png)

![Aplicación desplegada](docs/hito4/img/02-web-desplegada.png)

### 5.2 Experimento de drift
Se añadió a mano en el portal de Azure la regla `drift-manual` (puerto 8080) en el grupo de seguridad de red.

![Regla manual](docs/hito4/img/03-regla-manual.png)

El pipeline detectó la diferencia (código 2) y omitió el despliegue.

![Drift detectado](docs/hito4/img/04-drift-detectado.png)

Con `terraform apply` se eliminó la regla y la siguiente ejecución volvió a desplegar correctamente.

![Reconciliación](docs/hito4/img/05-reconciliacion.png)

![Ejecuciones del CD](docs/hito4/img/06-ejecuciones.png)

### 5.3 Seguridad y secretos
- **Sin contraseñas de Azure en GitHub:** el pipeline se autentica con OIDC mediante una identidad administrada, válida solo para la rama `main` de este repositorio.
- **GitHub Secrets:** identificadores de Azure, cuenta del estado y el fichero `terraform.tfvars` (`TFVARS`), que no se sube al repositorio.
- **Mínimo privilegio:** lectura en el grupo de recursos; un rol propio que permite leer la máquina y ejecutar comandos en ella; acceso de datos a la cuenta del estado de Terraform.
- **Red:** el pipeline no usa SSH. El puerto 22 solo admite la IP del administrador.

| Responsabilidad | Quién |
|---|---|
| Centros de datos, hardware, red física e hipervisor | Microsoft Azure |
| Sistema operativo de la máquina, contenedores, reglas de red, identidades, secretos y datos | Alumna |

### 5.4 Cumplimiento del RGPD
La máquina virtual, el disco con la base de datos, el estado de Terraform y la identidad del pipeline están en `spaincentral` (España, Unión Europea). Las imágenes publicadas en GHCR contienen código, no datos de usuarios.

**Limitación conocida:** la aplicación se sirve por HTTP, sin cifrado en tránsito. Antes de tratar datos personales reales habría que configurar HTTPS.
