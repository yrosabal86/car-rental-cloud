#!/bin/bash
# Script de arranque (cloud-init). Log en /var/log/user-data.log
set -euxo pipefail
exec > >(tee /var/log/user-data.log) 2>&1

export DEBIAN_FRONTEND=noninteractive
apt-get update -y
apt-get install -y docker.io docker-compose-v2 git
systemctl enable --now docker

# Swap de 2 GB: el build de React/Vite lo agradece en instancias pequenas
fallocate -l 2G /swapfile
chmod 600 /swapfile
mkswap /swapfile
swapon /swapfile
echo '/swapfile none swap sw 0 0' >> /etc/fstab

# Volumen EBS de datos: esperar a que aparezca, formatear solo la primera vez y montar
DEVICE="/dev/disk/by-id/nvme-Amazon_Elastic_Block_Store_${volume_id_nodash}"
for i in $(seq 1 60); do
  [ -e "$DEVICE" ] && break
  sleep 5
done
if ! blkid "$DEVICE"; then
  mkfs.ext4 -L pgdata "$DEVICE"
fi
mkdir -p /mnt/data
echo "LABEL=pgdata /mnt/data ext4 defaults,nofail 0 2" >> /etc/fstab
mount -a
mkdir -p /mnt/data/pgdata

# Codigo de la aplicacion
git clone --depth 1 --branch "${repo_branch}" "${repo_url}" /opt/car-rental
cd /opt/car-rental

# Secretos inyectados por Terraform (heredoc entre comillas: sin expansion de bash)
cat > .env <<'ENVEOF'
POSTGRES_USER=postgres
POSTGRES_PASSWORD=${postgres_password}
JWT_SECRET=${jwt_secret}
INTERNAL_API_KEY=${internal_api_key}
SEED_DEMO_DATA=true
ENVEOF
chmod 600 .env

# compose.yaml (hito 2) + compose.cloud.yaml (puerto 80 y datos en el EBS)
docker compose -f compose.yaml -f compose.cloud.yaml up -d --build
