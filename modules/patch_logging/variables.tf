variable "name_prefix" {
  description = "Prefix used in the log group name and KMS alias."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9][a-zA-Z0-9_.-]{0,31}$", var.name_prefix))
    error_message = "name_prefix must be 1-32 characters: letters, numbers, '_', '-' or '.'."
  }
}

variable "enable_cloudwatch_output" {
  description = "Create the encrypted CloudWatch Logs group (and KMS key, unless kms_key_arn is set)."
  type        = bool
  default     = true
}

variable "log_group_name" {
  description = "Log group name. null uses /aws/ssm/<name_prefix>/patching."
  type        = string
  default     = null

  validation {
    condition     = var.log_group_name == null || can(regex("^[a-zA-Z0-9_./#-]{1,512}$", coalesce(var.log_group_name, "x")))
    error_message = "log_group_name must be 1-512 characters: letters, numbers, '_', '-', '/', '.' or '#'."
  }
}

variable "log_retention_days" {
  description = "Retention for the log group. 365+ days supports common audit retention (e.g. NIST 800-53 AU-11)."
  type        = number
  default     = 365

  validation {
    condition     = contains([1, 3, 5, 7, 14, 30, 60, 90, 120, 150, 180, 365, 400, 545, 731, 1096, 1827, 2192, 2557, 2922, 3288, 3653], var.log_retention_days)
    error_message = "log_retention_days must be a value accepted by CloudWatch Logs."
  }
}

variable "kms_key_arn" {
  description = "Existing customer managed KMS key ARN for the log group. null creates a dedicated key with rotation enabled. An existing key's policy must allow the CloudWatch Logs service principal."
  type        = string
  default     = null

  validation {
    condition     = var.kms_key_arn == null || can(regex("^arn:aws[a-z-]*:kms:[a-z0-9-]+:[0-9]{12}:key/.+$", coalesce(var.kms_key_arn, "x")))
    error_message = "kms_key_arn must be a KMS key ARN."
  }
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
  description = "Optional S3 bucket that receives Run Command output. When set, the instance policy grants s3:PutObject under output_s3_key_prefix."
  type        = string
  default     = null
}

variable "output_s3_key_prefix" {
  description = "Key prefix for S3 output. Must match the patch_deployment module's output_s3_key_prefix."
  type        = string
  default     = "ssm/patching"
}

variable "tags" {
  description = "Tags applied to the KMS key and log group (merged with provider default_tags)."
  type        = map(string)
  default     = {}
}
