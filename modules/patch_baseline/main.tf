locals {
  is_windows = var.operating_system == "WINDOWS"

  # Patch Manager can't determine package release dates on Debian/Ubuntu, so
  # auto-approval delays are not supported there.
  supports_approval_delay = !contains(["UBUNTU", "DEBIAN"], var.operating_system)
}

resource "aws_ssm_patch_baseline" "this" {
  name             = var.name
  description      = var.description
  operating_system = var.operating_system

  approved_patches                     = var.approved_patches
  approved_patches_compliance_level    = var.approved_patches_compliance_level
  approved_patches_enable_non_security = local.is_windows ? null : var.approved_patches_enable_non_security

  rejected_patches        = var.rejected_patches
  rejected_patches_action = var.rejected_patches_action

  # Windows only: report nodes missing security updates the baseline did not approve.
  available_security_updates_compliance_status = local.is_windows ? var.available_security_updates_compliance_status : null

  dynamic "approval_rule" {
    for_each = var.approval_rules

    content {
      approve_after_days  = local.supports_approval_delay && approval_rule.value.approve_until_date == null ? coalesce(approval_rule.value.approve_after_days, 7) : null
      approve_until_date  = local.supports_approval_delay ? approval_rule.value.approve_until_date : null
      compliance_level    = approval_rule.value.compliance_level
      enable_non_security = local.is_windows ? null : approval_rule.value.enable_non_security

      patch_filter {
        key    = "PRODUCT"
        values = var.products
      }

      dynamic "patch_filter" {
        for_each = approval_rule.value.patch_filters

        content {
          key    = patch_filter.key
          values = patch_filter.value
        }
      }
    }
  }

  tags = var.tags

  lifecycle {
    precondition {
      condition     = local.supports_approval_delay || alltrue([for r in var.approval_rules : r.approve_after_days == null && r.approve_until_date == null])
      error_message = "approve_after_days / approve_until_date are not supported for ${var.operating_system} baselines; leave them unset."
    }
  }
}

# State migration from the pre-2026 resource address (no destroy/recreate).
moved {
  from = aws_ssm_patch_baseline.patch_baseline
  to   = aws_ssm_patch_baseline.this
}

resource "aws_ssm_default_patch_baseline" "this" {
  count = var.set_as_default ? 1 : 0

  baseline_id      = aws_ssm_patch_baseline.this.id
  operating_system = aws_ssm_patch_baseline.this.operating_system
}
