resource "aws_glue_catalog_database" "this" {
  name = replace("${var.name}_analytics", "-", "_")
}
data "aws_iam_policy_document" "assume" {
  statement {
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["glue.amazonaws.com"]
    }
  }
}
resource "aws_iam_role" "crawler" {
  name               = "${var.name}-glue-crawler"
  assume_role_policy = data.aws_iam_policy_document.assume.json
  tags               = var.tags
}
resource "aws_iam_role_policy" "crawler" {
  role = aws_iam_role.crawler.id
  policy = jsonencode({
    Version = "2012-10-17", Statement = [{
      Effect = "Allow", Action = ["s3:GetObject", "s3:ListBucket"], Resource = ["arn:aws:s3:::${var.raw_bucket_name}", "arn:aws:s3:::${var.raw_bucket_name}/*"]
      }, {
      Effect = "Allow", Action = ["glue:*"], Resource = "*"
      }, {
      Effect = "Allow", Action = ["kms:Decrypt"], Resource = var.kms_key_arn
      }, {
      Effect = "Allow", Action = ["logs:CreateLogGroup", "logs:CreateLogStream", "logs:PutLogEvents"], Resource = "*"
    }]
  })
}
resource "aws_glue_crawler" "this" {
  name          = "${var.name}-raw-events"
  database_name = aws_glue_catalog_database.this.name
  role          = aws_iam_role.crawler.arn
  s3_target {
    path = "s3://${var.raw_bucket_name}/diagnostic-events/"
  }
  schedule = "cron(0 * * * ? *)"
  tags     = var.tags
}
resource "aws_athena_workgroup" "this" {
  name = "${var.name}-analytics"
  configuration {
    enforce_workgroup_configuration    = true
    publish_cloudwatch_metrics_enabled = true
    result_configuration {
      output_location = "s3://${var.athena_results_bucket_name}/"
      encryption_configuration {
        encryption_option = "SSE_KMS"
        kms_key_arn       = var.kms_key_arn
      }
    }
  }
  tags = var.tags
}
