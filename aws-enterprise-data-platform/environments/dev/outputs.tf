output "ingestion_api_url" {
  value = module.ingestion.api_url
}
output "raw_bucket" {
  value = module.storage.raw_bucket_name
}
output "athena_database" {
  value = module.analytics.database_name
}
output "athena_workgroup" {
  value = module.analytics.workgroup_name
}
output "postgres_endpoint" {
  value = module.database.endpoint
}
output "postgres_secret_arn" {
  value     = module.database.secret_arn
  sensitive = true
}
