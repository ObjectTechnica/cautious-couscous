variable "name" {
  description = "Name of the patch baseline."
  type        = string

  validation {
    condition     = can(regex("^[a-zA-Z0-9_.-]{3,128}$", var.name))
    error_message = "name must be 3-128 characters: letters, numbers, '_', '-' or '.'."
  }
}

variable "description" {
  description = "Description of the patch baseline."
  type        = string
  default     = null

  validation {
    condition     = var.description == null || length(coalesce(var.description, "x")) <= 1024
    error_message = "description must be 1024 characters or fewer."
  }
}

variable "operating_system" {
  description = "Operating system the baseline applies to (for example WINDOWS, REDHAT_ENTERPRISE_LINUX, AMAZON_LINUX_2023)."
  type        = string

  validation {
    condition = contains([
      "WINDOWS", "AMAZON_LINUX", "AMAZON_LINUX_2", "AMAZON_LINUX_2022", "AMAZON_LINUX_2023",
      "ALMA_LINUX", "CENTOS", "DEBIAN", "MACOS", "ORACLE_LINUX", "RASPBIAN",
      "REDHAT_ENTERPRISE_LINUX", "ROCKY_LINUX", "SUSE", "UBUNTU",
    ], var.operating_system)
    error_message = "operating_system must be a value supported by aws_ssm_patch_baseline."
  }
}

variable "products" {
  description = "PRODUCT filter values added to every approval rule (for example [\"WindowsServer2022\"]). Check valid values with `aws ssm describe-patch-properties --operating-system <OS> --property PRODUCT`."
  type        = list(string)

  validation {
    condition     = length(var.products) > 0
    error_message = "products must contain at least one value (use [\"*\"] for all products)."
  }
}

variable "approval_rules" {
  description = <<-EOT
    Approval rules for the baseline (max 10). Each rule automatically gets a PRODUCT filter from var.products.
    - patch_filters: map of filter key => values, e.g. { CLASSIFICATION = ["SecurityUpdates"] }. Max 4 keys (PRODUCT is added for you).
    - approve_after_days / approve_until_date: mutually exclusive auto-approval delay (defaults to 7 days).
      Not supported for UBUNTU or DEBIAN; leave unset there.
    - compliance_level: CRITICAL | HIGH | MEDIUM | LOW | INFORMATIONAL | UNSPECIFIED.
    - enable_non_security: Linux only.
  EOT
  type = list(object({
    patch_filters       = map(list(string))
    approve_after_days  = optional(number)
    approve_until_date  = optional(string)
    compliance_level    = optional(string, "UNSPECIFIED")
    enable_non_security = optional(bool, false)
  }))

  validation {
    condition     = length(var.approval_rules) >= 1 && length(var.approval_rules) <= 10
    error_message = "Provide between 1 and 10 approval rules."
  }

  validation {
    condition     = alltrue([for r in var.approval_rules : length(r.patch_filters) <= 4 && !contains(keys(r.patch_filters), "PRODUCT")])
    error_message = "Each rule may have at most 4 patch_filters, and must not set PRODUCT (it is added from var.products)."
  }

  validation {
    condition     = alltrue([for r in var.approval_rules : !(r.approve_after_days != null && r.approve_until_date != null)])
    error_message = "approve_after_days and approve_until_date are mutually exclusive."
  }

  validation {
    condition     = alltrue([for r in var.approval_rules : r.approve_after_days == null || (coalesce(r.approve_after_days, 0) >= 0 && coalesce(r.approve_after_days, 0) <= 360)])
    error_message = "approve_after_days must be between 0 and 360."
  }

  validation {
    condition     = alltrue([for r in var.approval_rules : contains(["CRITICAL", "HIGH", "MEDIUM", "LOW", "INFORMATIONAL", "UNSPECIFIED"], r.compliance_level)])
    error_message = "compliance_level must be one of CRITICAL, HIGH, MEDIUM, LOW, INFORMATIONAL, UNSPECIFIED."
  }
}

variable "approved_patches" {
  description = "Explicitly approved patch IDs (e.g. KB numbers), in addition to the approval rules."
  type        = list(string)
  default     = []
}

variable "approved_patches_compliance_level" {
  description = "Compliance severity reported for explicitly approved patches that are missing."
  type        = string
  default     = "HIGH"

  validation {
    condition     = contains(["CRITICAL", "HIGH", "MEDIUM", "LOW", "INFORMATIONAL", "UNSPECIFIED"], var.approved_patches_compliance_level)
    error_message = "approved_patches_compliance_level must be one of CRITICAL, HIGH, MEDIUM, LOW, INFORMATIONAL, UNSPECIFIED."
  }
}

variable "approved_patches_enable_non_security" {
  description = "Linux only: allow non-security updates for explicitly approved patches."
  type        = bool
  default     = false
}

variable "rejected_patches" {
  description = "Patch IDs that must never be installed."
  type        = list(string)
  default     = []
}

variable "rejected_patches_action" {
  description = "BLOCK prevents rejected patches from installing even as dependencies; ALLOW_AS_DEPENDENCY permits them only as dependencies."
  type        = string
  default     = "BLOCK"

  validation {
    condition     = contains(["BLOCK", "ALLOW_AS_DEPENDENCY"], var.rejected_patches_action)
    error_message = "rejected_patches_action must be BLOCK or ALLOW_AS_DEPENDENCY."
  }
}

variable "available_security_updates_compliance_status" {
  description = "Windows only: compliance status for security updates that are available but not approved by this baseline. Ignored for other operating systems."
  type        = string
  default     = "NON_COMPLIANT"

  validation {
    condition     = contains(["COMPLIANT", "NON_COMPLIANT"], var.available_security_updates_compliance_status)
    error_message = "available_security_updates_compliance_status must be COMPLIANT or NON_COMPLIANT."
  }
}

variable "set_as_default" {
  description = "Register this baseline as the default baseline for its operating system in this account and Region (applies to nodes not in any patch group)."
  type        = bool
  default     = false
}

variable "tags" {
  description = "Tags applied to the patch baseline (merged with provider default_tags)."
  type        = map(string)
  default     = {}
}
