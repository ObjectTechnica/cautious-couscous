output "patch_baseline_ids" {
  description = "Map of baseline key to patch baseline ID."
  value       = { for k, m in module.patch_baseline : k => m.id }
}

output "patch_groups" {
  description = "Map of deployment key to patch group name (the value instances must carry in the patch group tag)."
  value       = { for k, m in module.patch_deployment : k => m.patch_group }
}

output "maintenance_window_ids" {
  description = "Map of deployment key to its maintenance window IDs (install, and scan when enabled)."
  value       = { for k, m in module.patch_deployment : k => m.maintenance_window_ids }
}

output "patch_group_tag_key" {
  description = "Tag key instances must use to join a patch group."
  value       = var.patch_group_tag_key
}

output "cloudwatch_log_group_name" {
  description = "CloudWatch Logs group receiving patching output, or null when disabled."
  value       = try(aws_cloudwatch_log_group.patching[0].name, null)
}

output "kms_key_arn" {
  description = "KMS key encrypting the patching log group, or null when CloudWatch output is disabled."
  value       = var.enable_cloudwatch_output ? local.log_kms_key : null
}

output "instance_patch_output_policy_json" {
  description = "IAM policy JSON to attach to the EC2 instance role so SSM Agent can write patching output to CloudWatch Logs/S3. Empty statement list when both outputs are disabled."
  value       = data.aws_iam_policy_document.instance_patch_output.json
}
