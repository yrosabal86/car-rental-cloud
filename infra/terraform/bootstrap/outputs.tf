output "state_bucket" {
  description = "Nombre del bucket: ponlo en backend.hcl"
  value       = aws_s3_bucket.state.bucket
}
