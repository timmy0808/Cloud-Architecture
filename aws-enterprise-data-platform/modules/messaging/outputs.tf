output "queue_url" {
  value = aws_sqs_queue.events.url
}
output "queue_arn" {
  value = aws_sqs_queue.events.arn
}
output "dlq_arn" {
  value = aws_sqs_queue.dlq.arn
}
output "dlq_name" {
  value = aws_sqs_queue.dlq.name
}

output "queue_name" {
  value = aws_sqs_queue.events.name
}
