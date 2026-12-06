output "patch_group" {
  description = "Patch group name registered against the baseline."
  value       = aws_ssm_patch_group.this.patch_group
}

output "maintenance_window_id" {
  description = "ID of the install (primary) maintenance window."
  value       = aws_ssm_maintenance_window.this["install"].id
}

output "scan_maintenance_window_id" {
  description = "ID of the scan-only maintenance window, or null when scan_schedule is not set."
  value       = try(aws_ssm_maintenance_window.this["scan"].id, null)
}

output "maintenance_window_ids" {
  description = "Map of window key (install, scan) to maintenance window ID."
  value       = { for k, w in aws_ssm_maintenance_window.this : k => w.id }
}

output "maintenance_window_task_ids" {
  description = "Map of window key (install, scan) to maintenance window task ID."
  value       = { for k, t in aws_ssm_maintenance_window_task.this : k => t.id }
}
