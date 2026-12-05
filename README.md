# Terraform AWS SSM Patch Management

Terraform for patching EC2 instances with AWS Systems Manager Patch Manager in AWS Commercial and AWS GovCloud (US). It creates custom patch baselines, patch groups, and staged (non-prod first, then prod) maintenance windows that run `AWS-RunPatchBaseline`. Output goes to a KMS-encrypted CloudWatch Logs group.

## Why maintenance windows instead of Quick Setup patch policies?

AWS recommends Quick Setup **patch policies** for new patching setups. However, patch policies are **not available in AWS GovCloud (US)** and run only in a subset of Commercial Regions. This repo uses maintenance windows plus patch groups, which work in both partitions. If you deploy only to a Commercial Region that supports patch policies and want organization-wide patching, consider patch policies instead.

## What gets created

| Resource | Purpose |
|---|---|
| `aws_ssm_patch_baseline` (per `patch_baselines` entry) | Custom baselines filtered by product and classification, with compliance severity levels |
| `aws_ssm_patch_group` (per `patch_deployments` entry) | Maps a patch group tag value to a baseline |
| `aws_ssm_maintenance_window` / `_target` / `_task` | Install window for each patch group, plus an optional daily **Scan** window to keep compliance data fresh |
| `aws_kms_key` + `aws_kms_alias` | Customer managed key with rotation, scoped to the patching log group (skipped if you pass `kms_key_arn`) |
| `aws_cloudwatch_log_group` | Encrypted Run Command output with 365-day default retention |

## Security and Well-Architected alignment

| Area | What this repo does |
|---|---|
| **Security: encryption in transit** | `use_fips_endpoint = true` by default, for FIPS 140-3 validated endpoints (provider and S3 backend) |
| **Security: encryption at rest** | Log group encrypted with a CMK (rotation on). State encrypted (`encrypt = true`), with optional CMK in `backend.hcl` |
| **Security: least privilege** | No hard-coded role ARNs or account IDs. Tasks use the SSM service-linked role in the current partition. The KMS key policy is scoped to one log group ARN. The instance role policy is generated for you, scoped to that log group |
| **Security: guard rails** | `allowed_account_ids` stops Terraform from running against the wrong account |
| **Operational excellence** | Patch groups are staged (non-prod 2nd Tuesday, prod 3rd Tuesday). Daily scans keep compliance current. Run Command output is centralized. Inputs are typed and validated. CI runs fmt, validate, tflint, Checkov, and terraform-docs |
| **Reliability** | Prod uses lower concurrency (`10%`) and a stricter error threshold (`1`). `cutoff` stops new tasks before the window closes |
| **Cost** | Patch Manager, maintenance windows, and Run Command add no extra charge. You pay for CloudWatch Logs ingestion and storage plus the one KMS key |
| **Compliance (NIST 800-53)** | Supports SI-2 (flaw remediation), RA-5 (scan visibility), AU-9/AU-11 (protected, retained logs), and SC-13/SC-28 (FIPS crypto, encryption at rest) |

## Prerequisites on the instances

1. SSM Agent installed and the instance registered as a managed node. The instance role needs `AmazonSSMManagedInstanceCore` (or an equivalent).
2. Attach the policy from the `instance_patch_output_policy_json` output to the instance role, so SSM Agent can write patch output to the log group.
3. Tag each instance with `Patch Group = <patch_group_name>` (for example `windows-prod`). If **tags in instance metadata** is enabled, use `PatchGroup` (no space) and set `patch_group_tag_key = "PatchGroup"`, because IMDS tags don't allow spaces in keys.

## Usage

```bash
cp backend.hcl.example backend.hcl            # state bucket in the SAME partition as your credentials
cp terraform.tfvars.example terraform.tfvars  # adjust tags, account guard rail, name prefix
terraform init -backend-config=backend.hcl
terraform plan -out=tfplan
terraform apply tfplan
```

Baselines and windows are data-driven. Add, remove, or change entries in `patch_baselines` and `patch_deployments` (see `variables.tf` for defaults):

```hcl
patch_baselines = {
  al2023 = {
    operating_system = "AMAZON_LINUX_2023"
    products         = ["AmazonLinux2023"]
    approval_rules = [
      { patch_filters = { CLASSIFICATION = ["Security"], SEVERITY = ["Critical", "Important"] }, approve_after_days = 7, compliance_level = "CRITICAL" },
    ]
  }
}

patch_deployments = {
  al2023-prod = {
    baseline_key     = "al2023"
    patch_group_name = "al2023-prod"
    schedule         = "cron(0 2 ? * SUN#2 *)"
    max_concurrency  = "10%"
    max_errors       = "1"
    scan_schedule    = "cron(0 6 ? * * *)"
  }
}
```

To list valid `PRODUCT` / `CLASSIFICATION` / `SEVERITY` values for your partition:

```bash
aws ssm describe-patch-properties --operating-system WINDOWS --property PRODUCT
aws ssm describe-patch-properties --operating-system REDHAT_ENTERPRISE_LINUX --property CLASSIFICATION
```

### Using the modules directly

```hcl
module "windows_baseline" {
  source           = "./modules/patch_baseline"
  name             = "acme-windows-patch-baseline"
  operating_system = "WINDOWS"
  products         = ["WindowsServer2022"]
  approval_rules = [
    { patch_filters = { CLASSIFICATION = ["CriticalUpdates", "SecurityUpdates"] }, approve_after_days = 7, compliance_level = "CRITICAL" },
  ]
}

module "windows_prod" {
  source            = "./modules/patch_deployment"
  name              = "acme-windows-prod"
  patch_baseline_id = module.windows_baseline.id
  patch_group_name  = "windows-prod"
  schedule          = "cron(0 19 ? * TUE#3 *)"
  schedule_timezone = "America/New_York"
}
```

## Upgrading from the 2024 version

`moved` blocks map every old module and resource address to the new one, so `terraform plan` should show **in-place updates, not destroy/create**. Review the plan for these intentional changes:

- **Schedules now match the documented intent.** The old windows used `cron(0 19 ? * 3#2 *)` with `schedule_offset = 1` and no time zone, so they ran **Wednesday 19:00 UTC**. The comment said "second Tuesday 7 PM EST". Windows now run Tuesday 19:00 `America/New_York`. To keep the old timing, set `schedule_timezone = "UTC"` and `schedule_offset = 1` on each deployment.
- **Baseline and window names** now come from `name_prefix`. Set `name` / `maintenance_window_name` on each entry to keep the old names. Patch group names (the instance tag values) are **unchanged**.
- **Windows approvals** are narrowed from "all classifications" to `CriticalUpdates`, `SecurityUpdates`, and `DefinitionUpdates`. Unapproved security updates now report `NON_COMPLIANT`.
- **Concurrency** is now percentage-based: non-prod `25%` / `10%`, prod `10%` / `1` (previously `100` / `50` everywhere).
- **Tagging variables** (`applicationName`, `costCenterId`, ...) are replaced by one `tags` map applied through `default_tags`.
- **Backend** moved to partial configuration with S3-native locking. The old hard-coded bucket was in `us-east-1` (Commercial) while the provider targeted GovCloud, so it couldn't work with one set of credentials. Run `terraform init -migrate-state -backend-config=backend.hcl`.
- `WindowsServer2012R2` and `RedhatEnterpriseLinux7` remain in the default product lists for compatibility, but both are past vendor end of support. Remove them once those instances are retired.

<!-- BEGIN_TF_DOCS -->
<!-- END_TF_DOCS -->

## License

MIT. See [LICENSE](LICENSE).
