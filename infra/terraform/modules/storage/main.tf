# Volumen en bloque cifrado para /var/lib/postgresql/data
resource "aws_ebs_volume" "data" {
  availability_zone = var.availability_zone
  size              = var.size_gb
  type              = "gp3"
  encrypted         = true

  tags = { Name = "${var.name}-data" }
}
