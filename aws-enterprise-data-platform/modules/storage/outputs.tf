output "raw_bucket_name" {
  value = aws_s3_bucket.this["raw"].id
}
output "curated_bucket_name" {
  value = aws_s3_bucket.this["curated"].id
}
output "athena_results_bucket_name" {
  value = aws_s3_bucket.this["athena-results"].id
}
