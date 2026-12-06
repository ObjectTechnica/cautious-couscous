locals {
  tags = merge(
    {
      ManagedBy = "Terraform"
      Module    = "cautious-couscous"
    },
    var.tags,
  )
}

module "patch_baseline" {
  source   = "./modules/patch_baseline"
  for_each = var.patch_baselines

  name             = coalesce(each.value.name, "${var.name_prefix}-${each.key}-patch-baseline")
  description      = each.value.description
  operating_system = each.value.operating_system
  products         = each.value.products
  approval_rules   = each.value.approval_rules

  approved_patches                             = each.value.approved_patches
  rejected_patches                             = each.value.rejected_patches
  available_security_updates_compliance_status = each.value.available_security_updates_compliance_status
  set_as_default                               = each.value.set_as_default
}

module "patch_logging" {
  source = "./modules/patch_logging"

  name_prefix                 = var.name_prefix
  enable_cloudwatch_output    = var.enable_cloudwatch_output
  log_retention_days          = var.log_retention_days
  kms_key_arn                 = var.kms_key_arn
  kms_deletion_window_in_days = var.kms_deletion_window_in_days
  output_s3_bucket_name       = var.output_s3_bucket_name
}

module "patch_deployment" {
  source   = "./modules/patch_deployment"
  for_each = var.patch_deployments

  name              = coalesce(each.value.maintenance_window_name, "${var.name_prefix}-${each.key}")
  description       = each.value.description
  patch_baseline_id = module.patch_baseline[each.value.baseline_key].id
  patch_group_name  = each.value.patch_group_name
  target_tag_key    = var.patch_group_tag_key

  enabled           = each.value.enabled
  schedule          = each.value.schedule
  schedule_timezone = var.schedule_timezone
  schedule_offset   = each.value.schedule_offset
  duration          = each.value.duration
  cutoff            = each.value.cutoff
  scan_schedule     = each.value.scan_schedule

  max_concurrency = each.value.max_concurrency
  max_errors      = each.value.max_errors
  reboot_option   = each.value.reboot_option

  cloudwatch_log_group_name = module.patch_logging.log_group_name
  output_s3_bucket_name     = var.output_s3_bucket_name
}

# State migration from the original per-module blocks to for_each instances,
# so existing deployments are updated in place rather than recreated.
moved {
  from = module.windows_patch_baseline
  to   = module.patch_baseline["windows"]
}

moved {
  from = module.linux_patch_baseline
  to   = module.patch_baseline["redhat"]
}

moved {
  from = module.windows_nonprod_patch_deployment
  to   = module.patch_deployment["windows-nonprod"]
}

moved {
  from = module.windows_prod_patch_deployment
  to   = module.patch_deployment["windows-prod"]
}

moved {
  from = module.linux_nonprod_patch_deployment
  to   = module.patch_deployment["redhat-nonprod"]
}

moved {
  from = module.linux_prod_patch_deployment
  to   = module.patch_deployment["redhat-prod"]
}
