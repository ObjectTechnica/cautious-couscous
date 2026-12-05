locals {
  # One entry per maintenance window: the install (or primary) window, plus an
  # optional scan-only window that keeps compliance data fresh between installs.
  all_windows = {
    install = {
      name          = var.name
      schedule      = var.schedule
      offset        = var.schedule_offset
      operation     = var.operation
      reboot_option = var.operation == "Install" ? var.reboot_option : "NoReboot"
    }
    scan = {
      name          = "${var.name}-scan"
      schedule      = var.scan_schedule
      offset        = null
      operation     = "Scan"
      reboot_option = "NoReboot"
    }
  }

  windows = { for k, w in local.all_windows : k => w if k == "install" || var.scan_schedule != null }
}

# Associates the patch baseline with the patch group. AWS-RunPatchBaseline
# resolves the baseline from the instance's "Patch Group"/"PatchGroup" tag.
resource "aws_ssm_patch_group" "this" {
  baseline_id = var.patch_baseline_id
  patch_group = var.patch_group_name
}

resource "aws_ssm_maintenance_window" "this" {
  for_each = local.windows

  name                       = each.value.name
  description                = var.description
  enabled                    = var.enabled
  schedule                   = each.value.schedule
  schedule_timezone          = var.schedule_timezone
  schedule_offset            = each.value.offset
  duration                   = var.duration
  cutoff                     = var.cutoff
  allow_unassociated_targets = false

  tags = var.tags

  lifecycle {
    precondition {
      condition     = var.cutoff < var.duration
      error_message = "cutoff must be less than duration."
    }
    precondition {
      condition     = each.value.offset == null || startswith(each.value.schedule, "cron(")
      error_message = "schedule_offset can only be used with a cron() schedule."
    }
  }
}

resource "aws_ssm_maintenance_window_target" "this" {
  for_each = local.windows

  window_id     = aws_ssm_maintenance_window.this[each.key].id
  name          = each.value.name
  description   = var.description
  resource_type = "INSTANCE"

  targets {
    key    = "tag:${var.target_tag_key}"
    values = [var.patch_group_name]
  }
}

resource "aws_ssm_maintenance_window_task" "this" {
  for_each = local.windows

  window_id       = aws_ssm_maintenance_window.this[each.key].id
  name            = each.value.name
  description     = var.description
  task_type       = "RUN_COMMAND"
  task_arn        = "AWS-RunPatchBaseline"
  priority        = 1
  max_concurrency = var.max_concurrency
  max_errors      = var.max_errors
  cutoff_behavior = "CANCEL_TASK"

  # service_role_arn is intentionally omitted: Systems Manager then uses the
  # AWSServiceRoleForAmazonSSM service-linked role in whichever partition this
  # runs in, without hard-coding an ARN.

  targets {
    key    = "WindowTargetIds"
    values = [aws_ssm_maintenance_window_target.this[each.key].id]
  }

  task_invocation_parameters {
    run_command_parameters {
      document_version     = "$DEFAULT"
      comment              = substr("${each.value.operation} via ${each.value.name}", 0, 100)
      output_s3_bucket     = var.output_s3_bucket_name
      output_s3_key_prefix = var.output_s3_bucket_name == null ? null : "${var.output_s3_key_prefix}/${each.value.name}"

      dynamic "cloudwatch_config" {
        for_each = var.cloudwatch_log_group_name == null ? [] : [var.cloudwatch_log_group_name]

        content {
          cloudwatch_log_group_name = cloudwatch_config.value
          cloudwatch_output_enabled = true
        }
      }

      parameter {
        name   = "Operation"
        values = [each.value.operation]
      }

      parameter {
        name   = "RebootOption"
        values = [each.value.reboot_option]
      }
    }
  }
}

# State migration from the pre-2026 resource addresses (no destroy/recreate).
moved {
  from = aws_ssm_patch_group.patch_group
  to   = aws_ssm_patch_group.this
}

moved {
  from = aws_ssm_maintenance_window.maintenance_window
  to   = aws_ssm_maintenance_window.this["install"]
}

moved {
  from = aws_ssm_maintenance_window_target.maintenance_window_target
  to   = aws_ssm_maintenance_window_target.this["install"]
}

moved {
  from = aws_ssm_maintenance_window_task.main_window_task
  to   = aws_ssm_maintenance_window_task.this["install"]
}
