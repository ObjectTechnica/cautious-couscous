output "log_group_name" {
  description = "Name of the patching log group, or null when CloudWatch output is disabled."
  value       = try(aws_cloudwatch_log_group.this[0].name, null)
}

output "log_group_arn" {
  description = "ARN of the patching log group, or null when CloudWatch output is disabled."
  value       = try(aws_cloudwatch_log_group.this[0].arn, null)
}

output "kms_key_arn" {
  description = "KMS key encrypting the log group (created or supplied), or null when CloudWatch output is disabled."
  value       = var.enable_cloudwatch_output ? local.kms_key_arn : null
}

output "instance_policy_json" {
  description = "IAM policy JSON for the EC2 instance role so SSM Agent can write patching output to CloudWatch Logs/S3. Has no statements when both outputs are disabled."
  value       = data.aws_iam_policy_document.instance_patch_output.json
}
