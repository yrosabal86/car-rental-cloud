# Ubuntu 24.04 LTS oficial de Canonical (la mas reciente en la region)
data "aws_ami" "ubuntu" {
  most_recent = true
  owners      = ["099720109477"] # Canonical

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

resource "aws_key_pair" "this" {
  key_name   = "${var.name}-key"
  public_key = var.ssh_public_key
}

resource "aws_instance" "app" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  vpc_security_group_ids      = [var.security_group_id]
  key_name                    = aws_key_pair.this.key_name
  associate_public_ip_address = true

  # Script de arranque: instala Docker, monta el EBS, clona el repo y lanza compose
  user_data = templatefile("${path.module}/user_data.sh.tpl", {
    volume_id_nodash  = replace(var.data_volume_id, "-", "")
    repo_url          = var.repo_url
    repo_branch       = var.repo_branch
    postgres_password = var.postgres_password
    jwt_secret        = var.jwt_secret
    internal_api_key  = var.internal_api_key
  })
  user_data_replace_on_change = true

  # IMDSv2 obligatorio (evita robo de credenciales por SSRF)
  metadata_options {
    http_endpoint = "enabled"
    http_tokens   = "required"
  }

  root_block_device {
    volume_size = 20
    volume_type = "gp3"
    encrypted   = true
  }

  tags = { Name = "${var.name}-app" }
}

resource "aws_volume_attachment" "data" {
  device_name                    = "/dev/sdf"
  volume_id                      = var.data_volume_id
  instance_id                    = aws_instance.app.id
  stop_instance_before_detaching = true # desmonta limpio al hacer destroy
}
