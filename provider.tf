# Credentials come from the standard AWS credential chain (environment, SSO
# profile, instance/role credentials, or CI OIDC). Nothing account-specific is
# hard-coded here; set AWS_PROFILE or use an assume_role block in a wrapper.
provider "aws" {
  region              = var.region
  use_fips_endpoint   = var.use_fips_endpoint
  allowed_account_ids = length(var.allowed_account_ids) > 0 ? var.allowed_account_ids : null

  default_tags {
    tags = local.tags
  }
}
