###
# Provider / account
###
variable "region" {
  description = "AWS Region to deploy into (Commercial or GovCloud)."
  type        = string
  default     = "us-gov-west-1"

  validation {
    condition     = can(regex("^[a-z]{2}(-gov|-iso[a-z]*)?-[a-z]+-[0-9]$", var.region))
    error_message = "region must be a valid AWS Region name, e.g. us-gov-west-1 or us-east-1."
  }
}

variable "use_fips_endpoint" {
  description = "Use FIPS 140-3 validated service endpoints. Leave true for GovCloud and FedRAMP workloads; FIPS endpoints exist only in US, GovCloud and Canada Regions."
  type        = bool
  default     = true
}

variable "allowed_account_ids" {
  description = "Guard rail: if set, Terraform refuses to run against any other AWS account ID."
  type        = list(string)
  default     = []

  validation {
    condition     = alltrue([for id in var.allowed_account_ids : can(regex("^[0-9]{12}$", id))])
    error_message = "allowed_account_ids must contain 12-digit AWS account IDs."
  }
}

variable "name_prefix" {
  description = "Prefix for generated resource names (baselines, windows, log group, KMS alias)."
  type        = string
  default     = "org"

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,31}$", var.name_prefix))
    error_message = "name_prefix must be 1-32 characters: letters, numbers, '_', '-' or '.'."
  }
}

variable "tags" {
  description = <<-EOT
    Tags applied to every resource through provider default_tags. Replaces the
    individual applicationName/businessUnit/costCenterId/... variables from the
    previous version; put those keys here instead.
  EOT
  type        = map(string)
  default     = {}
}

###
# Patching
###
variable "schedule_timezone" {
  description = "IANA time zone used to evaluate every maintenance window schedule."
  type        = string
  default     = "America/New_York"
}

variable "patch_group_tag_key" {
  description = "Instance tag key that places instances in a patch group: \"Patch Group\" or \"PatchGroup\" (required when instance metadata tags are enabled)."
  type        = string
  default     = "Patch Group"
}

variable "patch_baselines" {
  description = "Patch baselines to create, keyed by a short identifier referenced from patch_deployments. See modules/patch_baseline for field meanings."
  type = map(object({
    name             = optional(string)
    description      = optional(string)
    operating_system = string
    products         = list(string)
    approval_rules = list(object({
      patch_filters       = map(list(string))
      approve_after_days  = optional(number)
      approve_until_date  = optional(string)
      compliance_level    = optional(string, "UNSPECIFIED")
      enable_non_security = optional(bool, false)
    }))
    approved_patches                             = optional(list(string), [])
    rejected_patches                             = optional(list(string), [])
    available_security_updates_compliance_status = optional(string, "NON_COMPLIANT")
    set_as_default                               = optional(bool, false)
  }))

  default = {
    windows = {
      description      = "Approved Windows Server patch baseline"
      operating_system = "WINDOWS"
      products         = ["WindowsServer2012R2", "WindowsServer2016", "WindowsServer2019", "WindowsServer2022", "MicrosoftDefenderAntivirus"]
      approval_rules = [
        {
          # Security and critical fixes, plus Defender definition updates.
          # Approval delay is 0 because the rollout is ring-based: non-prod
          # patches on the 2nd Tuesday, prod a week later on the 3rd Tuesday.
          patch_filters      = { CLASSIFICATION = ["CriticalUpdates", "SecurityUpdates", "DefinitionUpdates"] }
          approve_after_days = 0
          compliance_level   = "CRITICAL"
        },
      ]
    }

    redhat = {
      description      = "Approved Red Hat Enterprise Linux patch baseline"
      operating_system = "REDHAT_ENTERPRISE_LINUX"
      products         = ["RedhatEnterpriseLinux7", "RedhatEnterpriseLinux8", "RedhatEnterpriseLinux9"]
      approval_rules = [
        {
          patch_filters      = { CLASSIFICATION = ["Security"] }
          approve_after_days = 0
          compliance_level   = "CRITICAL"
        },
        {
          patch_filters       = { CLASSIFICATION = ["Bugfix"] }
          approve_after_days  = 0
          compliance_level    = "MEDIUM"
          enable_non_security = true
        },
      ]
    }

    amazonlinux = {
      description      = "Approved Amazon Linux 2023 patch baseline"
      operating_system = "AMAZON_LINUX_2023"
      products         = ["AmazonLinux2023"]
      approval_rules = [
        {
          patch_filters      = { CLASSIFICATION = ["Security"] }
          approve_after_days = 0
          compliance_level   = "CRITICAL"
        },
        {
          patch_filters       = { CLASSIFICATION = ["Bugfix"] }
          approve_after_days  = 0
          compliance_level    = "MEDIUM"
          enable_non_security = true
        },
      ]
    }

    ubuntu = {
      description      = "Approved Ubuntu Server patch baseline"
      operating_system = "UBUNTU"
      products         = ["Ubuntu22.04", "Ubuntu24.04"]
      approval_rules = [
        {
          # Security updates at every priority. Ubuntu doesn't support
          # approval delays, so approve_after_days is intentionally unset.
          patch_filters    = { PRIORITY = ["Required", "Important", "Standard", "Optional", "Extra"] }
          compliance_level = "CRITICAL"
        },
      ]
    }
  }
}

variable "patch_deployments" {
  description = "Patch groups and maintenance windows, keyed by a short identifier. baseline_key must match a key in patch_baselines."
  type = map(object({
    baseline_key            = string
    patch_group_name        = string
    maintenance_window_name = optional(string)
    description             = optional(string)
    schedule                = string
    schedule_offset         = optional(number)
    duration                = optional(number, 5)
    cutoff                  = optional(number, 1)
    max_concurrency         = optional(string, "25%")
    max_errors              = optional(string, "10%")
    reboot_option           = optional(string, "RebootIfNeeded")
    scan_schedule           = optional(string)
    enabled                 = optional(bool, true)
  }))

  default = {
    windows-nonprod = {
      baseline_key     = "windows"
      patch_group_name = "windows-non-prod"
      description      = "Windows non-prod EC2 patching window"
      schedule         = "cron(0 19 ? * TUE#2 *)" # 2nd Tuesday, 19:00 (schedule_timezone)
      scan_schedule    = "cron(0 6 ? * * *)"      # daily compliance scan
    }
    windows-prod = {
      baseline_key     = "windows"
      patch_group_name = "windows-prod"
      description      = "Windows prod EC2 patching window"
      schedule         = "cron(0 19 ? * TUE#3 *)" # 3rd Tuesday, 19:00
      max_concurrency  = "10%"
      max_errors       = "1"
      scan_schedule    = "cron(0 6 ? * * *)"
    }
    redhat-nonprod = {
      baseline_key     = "redhat"
      patch_group_name = "redhat-nonprod"
      description      = "RHEL non-prod EC2 patching window"
      schedule         = "cron(0 19 ? * TUE#2 *)"
      scan_schedule    = "cron(0 6 ? * * *)"
    }
    redhat-prod = {
      baseline_key     = "redhat"
      patch_group_name = "redhat-prod"
      description      = "RHEL prod EC2 patching window"
      schedule         = "cron(0 19 ? * TUE#3 *)"
      max_concurrency  = "10%"
      max_errors       = "1"
      scan_schedule    = "cron(0 6 ? * * *)"
    }
    amazonlinux-nonprod = {
      baseline_key     = "amazonlinux"
      patch_group_name = "amazonlinux-nonprod"
      description      = "Amazon Linux 2023 non-prod EC2 patching window"
      schedule         = "cron(0 19 ? * TUE#2 *)"
      scan_schedule    = "cron(0 6 ? * * *)"
    }
    amazonlinux-prod = {
      baseline_key     = "amazonlinux"
      patch_group_name = "amazonlinux-prod"
      description      = "Amazon Linux 2023 prod EC2 patching window"
      schedule         = "cron(0 19 ? * TUE#3 *)"
      max_concurrency  = "10%"
      max_errors       = "1"
      scan_schedule    = "cron(0 6 ? * * *)"
    }
    ubuntu-nonprod = {
      baseline_key     = "ubuntu"
      patch_group_name = "ubuntu-nonprod"
      description      = "Ubuntu non-prod EC2 patching window"
      schedule         = "cron(0 19 ? * TUE#2 *)"
      scan_schedule    = "cron(0 6 ? * * *)"
    }
    ubuntu-prod = {
      baseline_key     = "ubuntu"
      patch_group_name = "ubuntu-prod"
      description      = "Ubuntu prod EC2 patching window"
      schedule         = "cron(0 19 ? * TUE#3 *)"
      max_concurrency  = "10%"
      max_errors       = "1"
      scan_schedule    = "cron(0 6 ? * * *)"
    }
  }

  validation {
    condition     = alltrue([for d in values(var.patch_deployments) : contains(keys(var.patch_baselines), d.baseline_key)])
    error_message = "Every patch_deployments[*].baseline_key must match a key in patch_baselines."
  }

  validation {
    condition     = length(distinct([for d in values(var.patch_deployments) : d.patch_group_name])) == length(var.patch_deployments)
    error_message = "patch_group_name values must be unique; a patch group can be registered to only one baseline."
  }
}

###
# Logging
###
variable "enable_cloudwatch_output" {
  description = "Send Run Command patching output to an encrypted CloudWatch Logs group."
  type        = bool
  default     = true
}

variable "log_retention_days" {
  description = "Retention for the patching log group. 365+ days supports common audit retention (e.g. NIST 800-53 AU-11)."
  type        = number
  default     = 365

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a value accepted by CloudWatch Logs."
  }
}

variable "kms_key_arn" {
  description = "Existing customer managed KMS key ARN for the log group. null creates a dedicated key with rotation enabled."
  type        = string
  default     = null
}

variable "kms_deletion_window_in_days" {
  description = "Waiting period before a created KMS key is deleted."
  type        = number
  default     = 30

  validation {
    condition     = var.kms_deletion_window_in_days >= 7 && var.kms_deletion_window_in_days <= 30
    error_message = "kms_deletion_window_in_days must be between 7 and 30."
  }
}

variable "output_s3_bucket_name" {
  description = "Optional existing S3 bucket for Run Command output (in addition to CloudWatch). null disables S3 output."
  type        = string
  default     = null
}
