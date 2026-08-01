# Deployment evidence

This page documents a successful deployment of the development environment in
AWS. Terraform created 62 resources spanning networking, ingestion, messaging,
storage, analytics, monitoring, security, and database services.

## Terraform deployment

The apply completed successfully with 62 resources added and no existing
resources changed or destroyed.

![Successful Terraform deployment](screenshots/Terraform%20Deployment.jpg)

Terraform exposes the deployed API endpoint, analytics resources, raw-data
bucket, and PostgreSQL endpoint as outputs. The database secret remains marked
as sensitive.

![Terraform outputs](screenshots/Output.jpg)

## Network architecture

The VPC resource map shows six subnets across two Availability Zones. Public
subnets route through the internet gateway, private application subnets use the
NAT gateway, and database subnets remain isolated.

![AWS VPC resource map](screenshots/Resource%20Map.jpg)

The subnet inventory confirms separate public, private application, and
database address ranges in both Availability Zones.

![AWS subnet inventory](screenshots/Subnets.jpg)

## Event ingestion

API Gateway exposes the `POST /events` route and integrates it with the
ingestion Lambda function.

![API Gateway event route](screenshots/API%20Gateway.jpg)

The deployment includes separate Lambda functions for synchronous API
ingestion and asynchronous event processing.

![AWS Lambda functions](screenshots/Lambda.jpg)

## Messaging and storage

The encrypted SQS events queue buffers incoming work. Messages that repeatedly
fail processing are moved to the encrypted dead-letter queue.

![SQS queue and dead-letter queue](screenshots/SQS.jpg)

The S3 data lake contains separate KMS-encrypted buckets for raw events,
curated data, and Athena query results.

![S3 data-lake buckets](screenshots/S3%20Buckets.jpg)

## Analytics

The scheduled AWS Glue crawler discovers raw event schemas and publishes table
metadata to the Glue Data Catalog for querying with Athena.

![AWS Glue crawler](screenshots/Glue%20Crawler.jpg)

## Publication note

Some screenshots contain AWS resource identifiers, API endpoints, database
endpoints, or the AWS account ID embedded in globally unique bucket names.
These values are not passwords, but redact them before publishing if the AWS
account should not be publicly identifiable. Never include access keys, secret
keys, session tokens, or Secrets Manager values in documentation.
