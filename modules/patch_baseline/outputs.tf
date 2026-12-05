output "id" {
  description = "ID (pb-*) of the patch baseline."
  value       = aws_ssm_patch_baseline.this.id
}

output "arn" {
  description = "ARN of the patch baseline."
  value       = aws_ssm_patch_baseline.this.arn
}

output "name" {
  description = "Name of the patch baseline."
  value       = aws_ssm_patch_baseline.this.name
}

output "operating_system" {
  description = "Operating system of the patch baseline."
  value       = aws_ssm_patch_baseline.this.operating_system
}
