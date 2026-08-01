# AWS Enterprise Data Platform

A portfolio-grade, security-conscious AWS data platform built with Terraform.

## Architecture

```text
API Gateway -> Lambda -> SQS -> Lambda processor -> S3 raw zone
                                           |-> SNS alerts
S3 raw zone -> Glue Data Catalog -> Athena
RDS PostgreSQL (private subnets) for operational workloads
CloudWatch dashboards, alarms, logs, KMS encryption, Secrets Manager
```

## Deployment evidence

The development environment has been deployed successfully in AWS. See the
[deployment evidence](architecture/deployment-evidence.md) for Terraform output
and screenshots of the provisioned networking, ingestion, messaging, storage,
and analytics resources.

## What this demonstrates

- Reusable Terraform modules
- VPC with public, private application, and isolated database subnets
- KMS encryption and private S3 buckets
- Event-driven ingestion with API Gateway, Lambda, SQS and DLQ
- Raw JSON data lake and Glue/Athena analytics
- Private RDS PostgreSQL with generated credentials in Secrets Manager
- CloudWatch monitoring, alarms and SNS notifications
- GitHub Actions validation and security scanning

## Important cost note

This project can create billable AWS resources, especially NAT Gateway and RDS. The development environment defaults to `single_nat_gateway = true` and a small RDS instance. Always run `terraform destroy` when finished.

## Prerequisites

- AWS account and AWS CLI credentials
- Terraform 1.7+
- Python 3.11+

## Deploy

```bash
cd environments/dev
cp terraform.tfvars.example terraform.tfvars
terraform init
terraform fmt -check -recursive
terraform validate
terraform plan
terraform apply
```

## Test the ingestion API

After apply:

```bash
API_URL=$(terraform output -raw ingestion_api_url)
curl -X POST "$API_URL/events" \
  -H "Content-Type: application/json" \
  -d '{"event_type":"diagnostic_result","source":"instrument-101","patient_token":"demo-123","result":"compatible","event_time":"2026-07-30T14:00:00Z"}'
```

Then query the raw data in Athena after the Glue crawler has run.

## Repository layout

```text
architecture/             Diagrams and design decisions
environments/dev/         Deployable development root module
modules/network/          VPC and subnet topology
modules/security/         KMS and notification topic
modules/storage/          Data-lake buckets
modules/messaging/        SQS queue and dead-letter queue
modules/database/         Private RDS PostgreSQL
modules/analytics/        Glue catalog, crawler and Athena workgroup
modules/ingestion/        API Gateway and Lambda functions
modules/monitoring/       CloudWatch dashboard and alarms
src/                      Lambda application code
tests/                    Unit tests
.github/workflows/        CI validation
```

## Security design

- S3 public access is blocked.
- S3, SQS, SNS and RDS use encryption.
- RDS is not publicly accessible and sits in isolated subnets.
- Database credentials are generated and stored by AWS Secrets Manager.
- Lambda IAM policies are scoped to required queues, buckets, logs and KMS keys.
- API payloads use a tokenized patient identifier; do not place PHI in this demo.

## Production improvements

- Replace NAT Gateway with VPC endpoints where practical.
- Add AWS WAF, API authorization and throttling policies.
- Use Aurora PostgreSQL or Multi-AZ RDS for production availability.
- Add Lake Formation permissions and row/column-level governance.
- Add cross-region replication and tested disaster-recovery runbooks.
- Add Terraform remote state with S3 state locking and CI OIDC deployment.
