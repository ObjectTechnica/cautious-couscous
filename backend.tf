# Partial backend configuration. Supply the environment-specific values at init:
#
#   terraform init -backend-config=backend.hcl
#
# See backend.hcl.example. The state bucket must live in the same partition
# (Commercial or GovCloud) as the credentials used to run Terraform.
terraform {
  backend "s3" {
    encrypt      = true
    use_lockfile = true # S3-native locking; DynamoDB locking is deprecated.
  }
}
