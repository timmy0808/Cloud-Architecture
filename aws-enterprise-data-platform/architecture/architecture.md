# AWS enterprise data platform architecture

This repository deploys an event-driven data platform in AWS. The current
development state contains **62 Terraform-managed AWS resources** in
`us-west-2`. Additional runtime artifacts, such as CloudWatch log groups, Glue
tables, the RDS-managed secret, and data objects, are created by AWS services
after deployment or first use.

The recorded development deployment completed successfully with 62 resources
added and no pre-existing resources changed or destroyed.

![Successful Terraform deployment](screenshots/Terraform%20Deployment.jpg)

## System overview

```mermaid
flowchart LR
    Client[API client] -->|POST /events| APIGW[API Gateway HTTP API]
    APIGW --> ApiLambda[Ingestion Lambda]
    ApiLambda -->|SendMessage| Queue[SQS events queue]
    Queue -->|Event source mapping| Processor[Processor Lambda]
    Queue -->|After repeated failures| DLQ[SQS dead-letter queue]
    Processor -->|KMS-encrypted JSON| Raw[S3 raw bucket]
    Raw --> Crawler[Glue crawler]
    Crawler --> Catalog[Glue Data Catalog]
    Catalog --> Athena[Athena workgroup]
    Athena -->|Query results| Results[S3 Athena-results bucket]

    LambdaSG[Lambda security group] -. permits PostgreSQL .-> RDS[(RDS PostgreSQL)]
    RDS --> Secret[Secrets Manager secret]

    Queue --> Metrics[CloudWatch metrics]
    DLQ --> Metrics
    ApiLambda --> Metrics
    Processor --> Metrics
    Metrics --> Dashboard[CloudWatch dashboard]
    Metrics --> Alarms[CloudWatch alarms]
    Alarms --> Alerts[SNS alerts topic]

    KMS[KMS customer-managed key] -. encrypts .-> Queue
    KMS -. encrypts .-> DLQ
    KMS -. encrypts .-> Raw
    KMS -. encrypts .-> Results
    KMS -. encrypts .-> RDS
    KMS -. encrypts .-> Alerts
```

The deployed VPC resource map confirms the six-subnet, two-Availability-Zone
topology and its internet gateway and NAT gateway paths.

![Deployed VPC resource map](screenshots/Resource%20Map.jpg)

## Request and data flow

1. A client sends a JSON event to the public API Gateway `POST /events` route.
2. API Gateway invokes the ingestion Lambda through an AWS proxy integration.
3. The ingestion Lambda validates required fields, adds an `ingested_at`
   timestamp, and publishes the event to the encrypted SQS events queue.
4. An event source mapping invokes the processor Lambda with batches from SQS.
5. The processor writes each event to the raw S3 bucket using a partitioned key:

   ```text
   diagnostic-events/year=YYYY/month=MM/day=DD/hour=HH/<uuid>.json
   ```

6. The processor reports individual batch failures so only unsuccessful SQS
   messages are retried. Messages that exceed the queue's receive limit move to
   the dead-letter queue.
7. The hourly Glue crawler scans the raw prefix and updates tables in the Glue
   Data Catalog.
8. Athena uses the catalog metadata to query raw S3 data and writes encrypted
   query results to the Athena-results bucket.

## Terraform-managed resource inventory

The counts below correspond to a default development deployment with one NAT
gateway and no alert email subscription.

| Area | AWS resources | Count | Purpose and interaction |
| --- | --- | ---: | --- |
| Network | 1 VPC, 6 subnets, 4 route tables, 6 route-table associations, 1 internet gateway, 1 NAT gateway, 1 Elastic IP | 20 | Provides public, private application, and isolated database network tiers across two Availability Zones. |
| Security and alerts | 1 KMS key, 1 KMS alias, 1 SNS topic | 3 | Encrypts supported services and provides the destination for alarm notifications. |
| Storage | 3 S3 buckets, 3 public-access blocks, 3 encryption configurations, 3 versioning configurations, 1 lifecycle configuration | 13 | Stores raw data, reserves a curated zone, and stores Athena results. |
| Messaging | 1 SQS events queue and 1 SQS dead-letter queue | 2 | Buffers ingestion traffic, supports retries, and isolates poison messages. |
| Ingestion application | 1 HTTP API, 1 integration, 1 route, 1 stage, 2 Lambda functions, 1 event source mapping, 1 Lambda permission, 1 security group, 1 IAM role, 1 inline policy, 2 managed-policy attachments | 13 | Accepts events, queues them, and writes processed events to S3. |
| Database | 1 RDS PostgreSQL instance, 1 DB subnet group, 1 security group | 3 | Provides a private operational database tier. It is provisioned but not currently used by either Lambda function. |
| Analytics | 1 Glue database, 1 Glue crawler, 1 Athena workgroup, 1 IAM role, 1 inline policy | 5 | Catalogs raw events and makes them queryable through Athena. |
| Monitoring | 1 CloudWatch dashboard and 2 CloudWatch alarms | 3 | Visualizes queue and Lambda metrics and alerts on DLQ messages or processor errors. |
| **Total** |  | **62** |  |

### Network resources

- VPC: `enterprise-data-platform-dev-vpc`, CIDR `10.40.0.0/16`.
- Two public subnets, one in each Availability Zone. They route to the internet
  gateway and host the NAT gateway path.
- Two private application subnets. Both Lambda functions attach to these
  subnets and reach AWS public service endpoints through the NAT gateway.
- Two isolated database subnets. Their route table has no default internet
  route.
- One public route table, two private route tables, and one database route
  table.
- Six route-table associations connect every subnet to the appropriate route
  table.
- The default development setting creates one NAT gateway and one Elastic IP
  in the first Availability Zone. Setting `single_nat_gateway = false` creates
  one NAT gateway per Availability Zone and increases the resource count.

The subnet inventory shows the two public, two private application, and two
isolated database subnets created in `us-west-2a` and `us-west-2b`.

![Deployed subnet inventory](screenshots/Subnets.jpg)

### Ingestion application resources

- API Gateway HTTP API: `enterprise-data-platform-dev-ingestion`.
- Route: `POST /events`.
- `$default` auto-deploy stage.
- AWS proxy integration between API Gateway and the ingestion Lambda.
- Ingestion Lambda: `enterprise-data-platform-dev-ingestion-api`.
- Processor Lambda: `enterprise-data-platform-dev-event-processor`.
- SQS-to-Lambda event source mapping with partial-batch failure reporting.
- API Gateway permission to invoke the ingestion Lambda.
- Lambda security group attached to both functions.
- A shared Lambda execution role with basic logging, VPC networking, SQS, S3,
  and KMS permissions.

Both functions run Python 3.12 from ZIP packages generated from
`src/api_handler` and `src/processor` during Terraform planning and apply.

The deployed API Gateway route exposes only `POST /events` and forwards
requests to the ingestion Lambda integration.

![API Gateway POST events route](screenshots/API%20Gateway.jpg)

The Lambda inventory confirms the separate ingestion and event-processing
functions.

![Deployed Lambda functions](screenshots/Lambda.jpg)

The processor function view confirms that SQS is configured as its event
source.

![Processor Lambda with SQS trigger](screenshots/lambda%202.jpg)

### Messaging resources

- Main queue: `enterprise-data-platform-dev-events`.
- Dead-letter queue: `enterprise-data-platform-dev-events-dlq`.
- Both queues use KMS encryption.
- The main queue has a 120-second visibility timeout and moves messages to the
  DLQ after five failed receives.
- The DLQ retains messages for 14 days.

![Encrypted SQS events queue and dead-letter queue](screenshots/SQS.jpg)

### Storage resources

- `raw`: immutable, source-aligned JSON events written by the processor.
- `curated`: reserved for transformed Parquet or Iceberg datasets; no current
  application writes to it.
- `athena-results`: Athena query-result output.
- All three buckets block public access, enable versioning, and use the
  customer-managed KMS key for default encryption.
- The raw bucket transitions objects to Standard-IA after 30 days and Glacier
  Instant Retrieval after 90 days.
- Development uses `force_destroy = true`, allowing Terraform teardown to
  remove non-empty buckets.

The deployed bucket inventory confirms the raw, curated, and Athena-results
data zones in `us-west-2`.

![Deployed S3 data-zone buckets](screenshots/S3.jpg)

### Database resources

- Private RDS PostgreSQL 16 instance:
  `enterprise-data-platform-dev-postgres`.
- The instance uses encrypted GP3 storage, a seven-day backup retention period,
  and an automatically generated master password.
- A DB subnet group spans the two isolated database subnets.
- The database security group permits PostgreSQL port 5432 only from the Lambda
  security group.
- Neither Lambda currently opens a database connection; this tier demonstrates
  a future operational workload boundary.

### Analytics resources

- Glue database: `enterprise_data_platform_dev_analytics`.
- Glue crawler: `enterprise-data-platform-dev-raw-events`.
- The crawler runs hourly against the raw bucket's `diagnostic-events/` prefix.
- A Glue IAM role permits catalog updates and access to encrypted raw objects.
- Athena workgroup: `enterprise-data-platform-dev-analytics`.
- The workgroup enforces its configuration, publishes CloudWatch metrics, and
  stores KMS-encrypted results in the Athena-results bucket.

The crawler is deployed with its hourly schedule and populates the catalog
from the raw S3 prefix.

![Deployed Glue crawler](screenshots/Glue%20Crawler.jpg)

The Athena query editor shows the generated `diagnostic_events` partitioned
table and successful end-to-end queries of the ingested test records.

![Successful Athena query of diagnostic events](screenshots/Athena.jpg)

### Monitoring resources

- CloudWatch dashboard: `enterprise-data-platform-dev-platform`.
- DLQ alarm fires when visible DLQ messages exceed zero.
- Processor-error alarm fires when processor Lambda errors exceed zero.
- Both alarms publish to the encrypted SNS alerts topic.
- An email subscription is created only when `alert_email` is set. It is not
  part of the default 62-resource deployment and must be confirmed by email.

CloudWatch SQS metrics show the test messages being sent, received, and
deleted, with no visible or in-flight backlog remaining.

![CloudWatch SQS processing metrics](screenshots/Cloudwatch.jpg)

Both Terraform-managed alarms are healthy: the processor has no Lambda errors
and the dead-letter queue has no visible messages.

![Healthy CloudWatch processor and DLQ alarms](screenshots/Cloudwatch%20alarms.jpg)

## AWS-created runtime artifacts

These are part of the deployed system but are not separate Terraform-managed
resources in the 62-resource count:

| Artifact | Created by | Purpose |
| --- | --- | --- |
| Secrets Manager master-user secret | RDS because `manage_master_user_password = true` | Stores the generated PostgreSQL administrator credentials. Terraform exposes only its sensitive ARN. |
| Lambda CloudWatch log groups and streams | Lambda on first invocation | Capture ingestion and processor runtime logs. |
| Glue catalog tables | Glue crawler after a successful crawl | Describe the S3 event schema and partitions for Athena. |
| Raw JSON objects | Processor Lambda | Persist accepted events in the raw data zone. |
| Athena result objects | Athena query execution | Store query metadata and results in the Athena-results bucket. |
| CloudWatch service metrics | API Gateway, Lambda, SQS, and Athena | Feed dashboards, alarms, and operational investigation. |

Terraform also creates local Lambda ZIP archives under `.terraform`; these are
deployment artifacts, not AWS resources.

## Network and security boundaries

- API Gateway is the only public application entry point. The current route has
  no authorizer, so it is suitable for demonstration rather than sensitive
  production traffic.
- Lambda functions run in private subnets with outbound access through NAT.
- RDS runs in isolated subnets and is not publicly accessible.
- S3 public access is blocked at every bucket.
- S3, SQS, SNS, and RDS storage use encryption at rest.
- Database credentials are generated and managed by RDS in Secrets Manager.
- IAM roles grant service-to-service access. The ingestion and processor
  functions currently share one execution role.
- Test payloads use tokenized identifiers; real PHI or secrets must not be sent
  through this demonstration endpoint.

## Screenshot checklist

Capture the following views and place sanitized images in
`architecture/screenshots/`.

| AWS console area | What to capture | What it demonstrates |
| --- | --- | --- |
| Terraform terminal | Final `Apply complete` line and nonsensitive outputs | Reproducible infrastructure deployment. |
| VPC resource map | VPC, six subnets, route tables, internet gateway, and NAT gateway | Multi-AZ network segmentation and routing. |
| VPC subnets | Names, Availability Zones, and CIDR blocks | Public, private application, and database tiers. |
| API Gateway routes | `POST /events` and its integration | Public ingestion entry point. |
| Lambda functions | Both function names and runtimes | Separation of ingestion and processing. |
| Lambda processor configuration | SQS trigger or event source mapping | Asynchronous queue consumption. |
| SQS queues | Main queue, DLQ, and encryption column | Buffering, failure isolation, and encryption. |
| S3 buckets | Raw, curated, and Athena-results buckets | Data-zone separation. |
| Raw S3 prefix | A partitioned test object path | Successful end-to-end ingestion. |
| RDS database | Available status, private accessibility, encryption, and subnet group | Isolated operational database tier. |
| Glue crawler | Ready state and successful last run | Automated schema discovery. |
| Glue Data Catalog | Generated database and table | Catalog metadata produced from S3. |
| Athena query editor | Selected workgroup/database and a successful test query | Queryable analytics layer. |
| CloudWatch dashboard | Queue depth and Lambda error widgets | Operational visibility. |
| CloudWatch alarms | DLQ and processor-error alarm states | Failure detection. |
| KMS customer-managed keys | Key alias and enabled rotation | Central encryption control. |

Before publishing, redact access keys, secret values, session tokens, personal
email addresses, and any account or endpoint identifiers you do not want public.

The current `KMS.jpg` screenshot shows the **AWS managed keys** page. Replace it
with a screenshot from **KMS → Customer managed keys** showing the
`alias/enterprise-data-platform-dev-platform` key, its enabled status, and key
rotation configuration before adding it to this document.

## Production improvements

- Add API authorization, throttling, access logging, restrictive CORS, and AWS
  WAF before accepting non-demo traffic.
- Replace NAT-based AWS service access with VPC endpoints where practical.
- Separate the ingestion and processor Lambda IAM roles.
- Narrow the Glue crawler's catalog permissions.
- Add explicit CloudWatch log groups with retention policies.
- Use Multi-AZ RDS or Aurora PostgreSQL and enable deletion protection.
- Set `force_destroy = false` for persistent S3 environments.
- Add Lake Formation governance and curated transformation jobs.
- Add remote Terraform state, locking, CI OIDC deployment, and disaster
  recovery procedures.
