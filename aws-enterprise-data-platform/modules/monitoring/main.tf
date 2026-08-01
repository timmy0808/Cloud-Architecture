resource "aws_cloudwatch_metric_alarm" "dlq" {
  alarm_name  = "${var.name}-dlq-messages"
  namespace   = "AWS/SQS"
  metric_name = "ApproximateNumberOfMessagesVisible"
  dimensions = {
    QueueName = var.dlq_name
  }
  statistic           = "Maximum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  alarm_actions       = [var.alerts_topic_arn]
  treat_missing_data  = "notBreaching"
  tags                = var.tags
}
resource "aws_cloudwatch_metric_alarm" "processor_errors" {
  alarm_name  = "${var.name}-processor-errors"
  namespace   = "AWS/Lambda"
  metric_name = "Errors"
  dimensions = {
    FunctionName = var.processor_function_name
  }
  statistic           = "Sum"
  period              = 300
  evaluation_periods  = 1
  threshold           = 0
  comparison_operator = "GreaterThanThreshold"
  alarm_actions       = [var.alerts_topic_arn]
  treat_missing_data  = "notBreaching"
  tags                = var.tags
}
resource "aws_cloudwatch_dashboard" "this" {
  dashboard_name = "${var.name}-platform"
  dashboard_body = jsonencode({
    widgets = [{
      type = "metric", x = 0, y = 0, width = 12, height = 6, properties = {
        title = "SQS Queue Depth", region = data.aws_region.current.name, metrics = [["AWS/SQS", "ApproximateNumberOfMessagesVisible", "QueueName", var.queue_name], [".", ".", "QueueName", var.dlq_name]], period = 300, stat = "Maximum"
      }
      }, {
      type = "metric", x = 12, y = 0, width = 12, height = 6, properties = {
        title = "Lambda Errors", region = data.aws_region.current.name, metrics = [["AWS/Lambda", "Errors", "FunctionName", var.api_function_name], [".", ".", "FunctionName", var.processor_function_name]], period = 300, stat = "Sum"
      }
    }]
  })
}
data "aws_region" "current" {

}
