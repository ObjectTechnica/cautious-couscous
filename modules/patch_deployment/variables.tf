variable "name" {
  description = "Name of the patching maintenance window. Also used as the prefix for the target, task and optional scan window."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_.-]{3,120}$", var.name))
    error_message = "name must be 3-120 characters: letters, numbers, '_', '-' or '.' (leaves room for the '-scan' suffix)."
  }
}

variable "description" {
  description = "Description used on the maintenance window, target and task."
  type        = string
  default     = null

  validation {
    condition     = var.description == null || length(coalesce(var.description, "x")) <= 128
    error_message = "description must be 128 characters or fewer."
  }
}

variable "patch_baseline_id" {
  description = "ID of the patch baseline to register for the patch group (output `id` of the patch_baseline module)."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_:/-]{20,128}$", var.patch_baseline_id))
    error_message = "patch_baseline_id must be a patch baseline ID (pb-...) or ARN."
  }
}

variable "patch_group_name" {
  description = "Patch group name. Instances join the group by carrying the tag `<target_tag_key>=<patch_group_name>`."
  type        = string

  validation {
    condition     = length(var.patch_group_name) >= 1 && length(var.patch_group_name) <= 256
    error_message = "patch_group_name must be 1-256 characters."
  }
}

variable "target_tag_key" {
  description = "Instance tag key that identifies the patch group. AWS accepts only \"Patch Group\" or \"PatchGroup\"; use \"PatchGroup\" when tags in instance metadata (IMDS) are enabled, because that setting disallows spaces in tag keys."
  type        = string
  default     = "Patch Group"

  validation {
    condition     = contains(["Patch Group", "PatchGroup"], var.target_tag_key)
    error_message = "target_tag_key must be \"Patch Group\" or \"PatchGroup\"."
  }
}

variable "enabled" {
  description = "Whether the maintenance window(s) are enabled."
  type        = bool
  default     = true
}

variable "schedule" {
  description = "cron() or rate() expression for the install window, e.g. \"cron(0 19 ? * TUE#2 *)\" for 19:00 on the second Tuesday."
  type        = string

  validation {
    condition     = can(regex("^(cron|rate|at)\\(.+\\)$", var.schedule))
    error_message = "schedule must be a cron(), rate() or at() expression."
  }
}

variable "schedule_timezone" {
  description = "IANA time zone the schedule is evaluated in (e.g. America/New_York). Defaults to UTC."
  type        = string
  default     = "UTC"
}

variable "schedule_offset" {
  description = "Days (1-6) to wait after the cron date before running. Only valid with cron() schedules. null = no offset."
  type        = number
  default     = null

  validation {
    condition     = var.schedule_offset == null || (coalesce(var.schedule_offset, 1) >= 1 && coalesce(var.schedule_offset, 1) <= 6)
    error_message = "schedule_offset must be between 1 and 6, or null."
  }
}

variable "duration" {
  description = "Length of the maintenance window in hours (1-24)."
  type        = number
  default     = 5

  validation {
    condition     = var.duration >= 1 && var.duration <= 24
    error_message = "duration must be between 1 and 24 hours."
  }
}

variable "cutoff" {
  description = "Hours before the end of the window when no new tasks are started. Must be less than duration."
  type        = number
  default     = 1

  validation {
    condition     = var.cutoff >= 0 && var.cutoff <= 23
    error_message = "cutoff must be between 0 and 23 hours."
  }
}

variable "max_concurrency" {
  description = "Maximum targets patched in parallel: a number or a percentage (e.g. \"25%\")."
  type        = string
  default     = "25%"

  validation {
    condition     = can(regex("^([1-9][0-9]*|[1-9][0-9]%|[1-9]%|100%)$", var.max_concurrency))
    error_message = "max_concurrency must be a positive number or a percentage between 1% and 100%."
  }
}

variable "max_errors" {
  description = "Errors allowed before the task stops being sent to new targets: a number or a percentage (e.g. \"10%\")."
  type        = string
  default     = "10%"

  validation {
    condition     = can(regex("^([1-9][0-9]*|[0]|[1-9][0-9]%|[0-9]%|100%)$", var.max_errors))
    error_message = "max_errors must be zero, a number, or a percentage between 0% and 100%."
  }
}

variable "operation" {
  description = "AWS-RunPatchBaseline Operation for the main task: Install or Scan."
  type        = string
  default     = "Install"

  validation {
    condition     = contains(["Install", "Scan"], var.operation)
    error_message = "operation must be Install or Scan."
  }
}

variable "reboot_option" {
  description = "AWS-RunPatchBaseline RebootOption: RebootIfNeeded or NoReboot. NoReboot leaves nodes in a pending-reboot (non-compliant) state until rebooted."
  type        = string
  default     = "RebootIfNeeded"

  validation {
    condition     = contains(["RebootIfNeeded", "NoReboot"], var.reboot_option)
    error_message = "reboot_option must be RebootIfNeeded or NoReboot."
  }
}

variable "scan_schedule" {
  description = "Optional cron()/rate() expression for a separate Scan-only window that refreshes patch compliance data between install windows (e.g. \"cron(0 6 ? * * *)\" daily). null disables it."
  type        = string
  default     = null

  validation {
    condition     = var.scan_schedule == null || can(regex("^(cron|rate)\\(.+\\)$", coalesce(var.scan_schedule, "rate(1 day)")))
    error_message = "scan_schedule must be a cron() or rate() expression, or null."
  }
}

variable "cloudwatch_log_group_name" {
  description = "Existing CloudWatch Logs group that receives Run Command output (should be KMS-encrypted with defined retention). null disables CloudWatch output. Instances' role needs permission to write to it."
  type        = string
  default     = null
}

variable "output_s3_bucket_name" {
  description = "Optional S3 bucket for Run Command output. null disables S3 output."
  type        = string
  default     = null
}

variable "output_s3_key_prefix" {
  description = "Key prefix for Run Command output in output_s3_bucket_name."
  type        = string
  default     = "ssm/patching"
}

variable "tags" {
  description = "Tags applied to the maintenance window(s) (merged with provider default_tags)."
  type        = map(string)
  default     = {}
}
