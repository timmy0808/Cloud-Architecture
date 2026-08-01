output "api_url" {
  value = aws_apigatewayv2_api.this.api_endpoint
}
output "lambda_security_group_id" {
  value = aws_security_group.lambda.id
}
output "api_function_name" {
  value = aws_lambda_function.api.function_name
}
output "processor_function_name" {
  value = aws_lambda_function.processor.function_name
}
