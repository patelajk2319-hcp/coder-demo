output "coder_access_url" {
  description = "URL at which the Coder dashboard is reachable"
  value       = var.coder_access_url
}

output "postgres_connection_url" {
  description = "PostgreSQL connection string used by Coder"
  value       = local.postgres_connection_url
  sensitive   = true
}
