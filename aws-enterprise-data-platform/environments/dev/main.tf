locals {
  name = "${var.project_name}-${var.environment}"
  common_tags = {
    Project = var.project_name, Environment = var.environment, ManagedBy = "Terraform", Portfolio = "true"
  }
}
module "network" {
  source             = "../../modules/network"
  name               = local.name
  vpc_cidr           = var.vpc_cidr
  single_nat_gateway = var.single_nat_gateway
  tags               = local.common_tags
}
module "security" {
  source      = "../../modules/security"
  name        = local.name
  alert_email = var.alert_email
  tags        = local.common_tags
}
module "storage" {
  source      = "../../modules/storage"
  name        = local.name
  kms_key_arn = module.security.kms_key_arn
  tags        = local.common_tags
}
module "messaging" {
  source      = "../../modules/messaging"
  name        = local.name
  kms_key_arn = module.security.kms_key_arn
  tags        = local.common_tags
}
module "ingestion" {
  source               = "../../modules/ingestion"
  name                 = local.name
  vpc_id               = module.network.vpc_id
  private_subnet_ids   = module.network.private_subnet_ids
  queue_url            = module.messaging.queue_url
  queue_arn            = module.messaging.queue_arn
  raw_bucket_name      = module.storage.raw_bucket_name
  kms_key_arn          = module.security.kms_key_arn
  api_source_dir       = "${path.root}/../../src/api_handler"
  processor_source_dir = "${path.root}/../../src/processor"
  tags                 = local.common_tags
}
module "database" {
  source                    = "../../modules/database"
  name                      = local.name
  vpc_id                    = module.network.vpc_id
  subnet_ids                = module.network.database_subnet_ids
  allowed_security_group_id = module.ingestion.lambda_security_group_id
  kms_key_arn               = module.security.kms_key_arn
  instance_class            = var.db_instance_class
  tags                      = local.common_tags
}
module "analytics" {
  source                     = "../../modules/analytics"
  name                       = local.name
  raw_bucket_name            = module.storage.raw_bucket_name
  athena_results_bucket_name = module.storage.athena_results_bucket_name
  kms_key_arn                = module.security.kms_key_arn
  tags                       = local.common_tags
}
module "monitoring" {
  source                  = "../../modules/monitoring"
  name                    = local.name
  queue_name              = module.messaging.queue_name
  dlq_name                = module.messaging.dlq_name
  api_function_name       = module.ingestion.api_function_name
  processor_function_name = module.ingestion.processor_function_name
  alerts_topic_arn        = module.security.alerts_topic_arn
  tags                    = local.common_tags
}
