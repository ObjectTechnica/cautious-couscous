# Terraform AWS SSM Patch Management

Terraform for patching EC2 instances with AWS Systems Manager Patch Manager in AWS Commercial and AWS GovCloud (US). It creates custom patch baselines, patch groups, and staged (non-prod first, then prod) maintenance windows that run `AWS-RunPatchBaseline`. Output goes to a KMS-encrypted CloudWatch Logs group.

## Default coverage

| Baseline key | OS | Products | Approval | Patch groups (non-prod 2nd Tue / prod 3rd Tue) |
|---|---|---|---|---|
| `windows` | Windows Server | 2012 R2*, 2016, 2019, 2022, Defender | Critical, Security, and Definition updates | `windows-non-prod`, `windows-prod` |
| `redhat` | RHEL | 7*, 8, 9 | Security + Bugfix | `redhat-nonprod`, `redhat-prod` |
| `amazonlinux` | Amazon Linux 2023 | AL2023 | Security + Bugfix | `amazonlinux-nonprod`, `amazonlinux-prod` |
| `ubuntu` | Ubuntu Server | 22.04, 24.04 | Security updates, all priorities | `ubuntu-nonprod`, `ubuntu-prod` |

\* Past vendor end of support; kept for compatibility. Amazon Linux 2 is not included because it reached end of support on 2026-06-30. Ubuntu baselines can't use approval delays (`approve_after_days`/`approve_until_date`), and the module rejects them for Ubuntu and Debian.

Before the first apply in each partition, confirm the product names exist there:

```bash
for os in WINDOWS REDHAT_ENTERPRISE_LINUX AMAZON_LINUX_2023 UBUNTU; do
  aws ssm describe-patch-properties --operating-system "$os" --property PRODUCT --query 'Properties[].Product' --output text
done
```

## Why maintenance windows instead of Quick Setup patch policies?

AWS recommends Quick Setup **patch policies** for new patching setups. However, patch policies are **not available in AWS GovCloud (US)** and run only in a subset of Commercial Regions. This repo uses maintenance windows plus patch groups, which work in both partitions. If you deploy only to a Commercial Region that supports patch policies and want organization-wide patching, consider patch policies instead.

## What gets created

| Resource | Purpose |
|---|---|
| `aws_ssm_patch_baseline` (per `patch_baselines` entry) | Custom baselines filtered by product and classification, with compliance severity levels |
| `aws_ssm_patch_group` (per `patch_deployments` entry) | Maps a patch group tag value to a baseline |
| `aws_ssm_maintenance_window` / `_target` / `_task` | Install window for each patch group, plus an optional daily **Scan** window to keep compliance data fresh |
| `aws_kms_key` + `aws_kms_alias` (`modules/patch_logging`) | Customer managed key with rotation, scoped to the patching log group (skipped if you pass `kms_key_arn`) |
| `aws_cloudwatch_log_group` (`modules/patch_logging`) | Encrypted Run Command output with 365-day default retention |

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

module "patch_logging" {
  source      = "./modules/patch_logging"
  name_prefix = "acme"
}

module "windows_prod" {
  source                    = "./modules/patch_deployment"
  name                      = "acme-windows-prod"
  patch_baseline_id         = module.windows_baseline.id
  patch_group_name          = "windows-prod"
  schedule                  = "cron(0 19 ? * TUE#3 *)"
  schedule_timezone         = "America/New_York"
  cloudwatch_log_group_name = module.patch_logging.log_group_name
}

# Attach module.patch_logging.instance_policy_json to the EC2 instance role.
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
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | ~> 6.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | ~> 6.0 |

## Modules

| Name | Source | Version |
|------|--------|---------|
| <a name="module_patch_baseline"></a> [patch\_baseline](#module\_patch\_baseline) | ./modules/patch_baseline | n/a |
| <a name="module_patch_deployment"></a> [patch\_deployment](#module\_patch\_deployment) | ./modules/patch_deployment | n/a |

## Resources

| Name | Type |
|------|------|
| [aws_cloudwatch_log_group.patching](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_kms_alias.patching_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.patching_logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.instance_patch_output](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.patching_logs_kms](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |
| [aws_service_principal.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/service_principal) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_allowed_account_ids"></a> [allowed\_account\_ids](#input\_allowed\_account\_ids) | Guard rail: if set, Terraform refuses to run against any other AWS account ID. | `list(string)` | `[]` | no |
| <a name="input_enable_cloudwatch_output"></a> [enable\_cloudwatch\_output](#input\_enable\_cloudwatch\_output) | Send Run Command patching output to an encrypted CloudWatch Logs group. | `bool` | `true` | no |
| <a name="input_kms_deletion_window_in_days"></a> [kms\_deletion\_window\_in\_days](#input\_kms\_deletion\_window\_in\_days) | Waiting period before a created KMS key is deleted. | `number` | `30` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | Existing customer managed KMS key ARN for the log group. null creates a dedicated key with rotation enabled. | `string` | `null` | no |
| <a name="input_log_retention_days"></a> [log\_retention\_days](#input\_log\_retention\_days) | Retention for the patching log group. 365+ days supports common audit retention (e.g. NIST 800-53 AU-11). | `number` | `365` | no |
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | Prefix for generated resource names (baselines, windows, log group, KMS alias). | `string` | `"org"` | no |
| <a name="input_output_s3_bucket_name"></a> [output\_s3\_bucket\_name](#input\_output\_s3\_bucket\_name) | Optional existing S3 bucket for Run Command output (in addition to CloudWatch). null disables S3 output. | `string` | `null` | no |
| <a name="input_patch_baselines"></a> [patch\_baselines](#input\_patch\_baselines) | Patch baselines to create, keyed by a short identifier referenced from patch\_deployments. See modules/patch\_baseline for field meanings. | <pre>map(object({<br/>    name             = optional(string)<br/>    description      = optional(string)<br/>    operating_system = string<br/>    products         = list(string)<br/>    approval_rules = list(object({<br/>      patch_filters       = map(list(string))<br/>      approve_after_days  = optional(number)<br/>      approve_until_date  = optional(string)<br/>      compliance_level    = optional(string, "UNSPECIFIED")<br/>      enable_non_security = optional(bool, false)<br/>    }))<br/>    approved_patches                             = optional(list(string), [])<br/>    rejected_patches                             = optional(list(string), [])<br/>    available_security_updates_compliance_status = optional(string, "NON_COMPLIANT")<br/>    set_as_default                               = optional(bool, false)<br/>  }))</pre> | <pre>{<br/>  "amazonlinux": {<br/>    "approval_rules": [<br/>      {<br/>        "approve_after_days": 0,<br/>        "compliance_level": "CRITICAL",<br/>        "patch_filters": {<br/>          "CLASSIFICATION": [<br/>            "Security"<br/>          ]<br/>        }<br/>      },<br/>      {<br/>        "approve_after_days": 0,<br/>        "compliance_level": "MEDIUM",<br/>        "enable_non_security": true,<br/>        "patch_filters": {<br/>          "CLASSIFICATION": [<br/>            "Bugfix"<br/>          ]<br/>        }<br/>      }<br/>    ],<br/>    "description": "Approved Amazon Linux 2023 patch baseline",<br/>    "operating_system": "AMAZON_LINUX_2023",<br/>    "products": [<br/>      "AmazonLinux2023"<br/>    ]<br/>  },<br/>  "redhat": {<br/>    "approval_rules": [<br/>      {<br/>        "approve_after_days": 0,<br/>        "compliance_level": "CRITICAL",<br/>        "patch_filters": {<br/>          "CLASSIFICATION": [<br/>            "Security"<br/>          ]<br/>        }<br/>      },<br/>      {<br/>        "approve_after_days": 0,<br/>        "compliance_level": "MEDIUM",<br/>        "enable_non_security": true,<br/>        "patch_filters": {<br/>          "CLASSIFICATION": [<br/>            "Bugfix"<br/>          ]<br/>        }<br/>      }<br/>    ],<br/>    "description": "Approved Red Hat Enterprise Linux patch baseline",<br/>    "operating_system": "REDHAT_ENTERPRISE_LINUX",<br/>    "products": [<br/>      "RedhatEnterpriseLinux7",<br/>      "RedhatEnterpriseLinux8",<br/>      "RedhatEnterpriseLinux9"<br/>    ]<br/>  },<br/>  "ubuntu": {<br/>    "approval_rules": [<br/>      {<br/>        "compliance_level": "CRITICAL",<br/>        "patch_filters": {<br/>          "PRIORITY": [<br/>            "Required",<br/>            "Important",<br/>            "Standard",<br/>            "Optional",<br/>            "Extra"<br/>          ]<br/>        }<br/>      }<br/>    ],<br/>    "description": "Approved Ubuntu Server patch baseline",<br/>    "operating_system": "UBUNTU",<br/>    "products": [<br/>      "Ubuntu22.04",<br/>      "Ubuntu24.04"<br/>    ]<br/>  },<br/>  "windows": {<br/>    "approval_rules": [<br/>      {<br/>        "approve_after_days": 0,<br/>        "compliance_level": "CRITICAL",<br/>        "patch_filters": {<br/>          "CLASSIFICATION": [<br/>            "CriticalUpdates",<br/>            "SecurityUpdates",<br/>            "DefinitionUpdates"<br/>          ]<br/>        }<br/>      }<br/>    ],<br/>    "description": "Approved Windows Server patch baseline",<br/>    "operating_system": "WINDOWS",<br/>    "products": [<br/>      "WindowsServer2012R2",<br/>      "WindowsServer2016",<br/>      "WindowsServer2019",<br/>      "WindowsServer2022",<br/>      "MicrosoftDefenderAntivirus"<br/>    ]<br/>  }<br/>}</pre> | no |
| <a name="input_patch_deployments"></a> [patch\_deployments](#input\_patch\_deployments) | Patch groups and maintenance windows, keyed by a short identifier. baseline\_key must match a key in patch\_baselines. | <pre>map(object({<br/>    baseline_key            = string<br/>    patch_group_name        = string<br/>    maintenance_window_name = optional(string)<br/>    description             = optional(string)<br/>    schedule                = string<br/>    schedule_offset         = optional(number)<br/>    duration                = optional(number, 5)<br/>    cutoff                  = optional(number, 1)<br/>    max_concurrency         = optional(string, "25%")<br/>    max_errors              = optional(string, "10%")<br/>    reboot_option           = optional(string, "RebootIfNeeded")<br/>    scan_schedule           = optional(string)<br/>    enabled                 = optional(bool, true)<br/>  }))</pre> | <pre>{<br/>  "amazonlinux-nonprod": {<br/>    "baseline_key": "amazonlinux",<br/>    "description": "Amazon Linux 2023 non-prod EC2 patching window",<br/>    "patch_group_name": "amazonlinux-nonprod",<br/>    "scan_schedule": "cron(0 6 ? * * *)",<br/>    "schedule": "cron(0 19 ? * TUE#2 *)"<br/>  },<br/>  "amazonlinux-prod": {<br/>    "baseline_key": "amazonlinux",<br/>    "description": "Amazon Linux 2023 prod EC2 patching window",<br/>    "max_concurrency": "10%",<br/>    "max_errors": "1",<br/>    "patch_group_name": "amazonlinux-prod",<br/>    "scan_schedule": "cron(0 6 ? * * *)",<br/>    "schedule": "cron(0 19 ? * TUE#3 *)"<br/>  },<br/>  "redhat-nonprod": {<br/>    "baseline_key": "redhat",<br/>    "description": "RHEL non-prod EC2 patching window",<br/>    "patch_group_name": "redhat-nonprod",<br/>    "scan_schedule": "cron(0 6 ? * * *)",<br/>    "schedule": "cron(0 19 ? * TUE#2 *)"<br/>  },<br/>  "redhat-prod": {<br/>    "baseline_key": "redhat",<br/>    "description": "RHEL prod EC2 patching window",<br/>    "max_concurrency": "10%",<br/>    "max_errors": "1",<br/>    "patch_group_name": "redhat-prod",<br/>    "scan_schedule": "cron(0 6 ? * * *)",<br/>    "schedule": "cron(0 19 ? * TUE#3 *)"<br/>  },<br/>  "ubuntu-nonprod": {<br/>    "baseline_key": "ubuntu",<br/>    "description": "Ubuntu non-prod EC2 patching window",<br/>    "patch_group_name": "ubuntu-nonprod",<br/>    "scan_schedule": "cron(0 6 ? * * *)",<br/>    "schedule": "cron(0 19 ? * TUE#2 *)"<br/>  },<br/>  "ubuntu-prod": {<br/>    "baseline_key": "ubuntu",<br/>    "description": "Ubuntu prod EC2 patching window",<br/>    "max_concurrency": "10%",<br/>    "max_errors": "1",<br/>    "patch_group_name": "ubuntu-prod",<br/>    "scan_schedule": "cron(0 6 ? * * *)",<br/>    "schedule": "cron(0 19 ? * TUE#3 *)"<br/>  },<br/>  "windows-nonprod": {<br/>    "baseline_key": "windows",<br/>    "description": "Windows non-prod EC2 patching window",<br/>    "patch_group_name": "windows-non-prod",<br/>    "scan_schedule": "cron(0 6 ? * * *)",<br/>    "schedule": "cron(0 19 ? * TUE#2 *)"<br/>  },<br/>  "windows-prod": {<br/>    "baseline_key": "windows",<br/>    "description": "Windows prod EC2 patching window",<br/>    "max_concurrency": "10%",<br/>    "max_errors": "1",<br/>    "patch_group_name": "windows-prod",<br/>    "scan_schedule": "cron(0 6 ? * * *)",<br/>    "schedule": "cron(0 19 ? * TUE#3 *)"<br/>  }<br/>}</pre> | no |
| <a name="input_patch_group_tag_key"></a> [patch\_group\_tag\_key](#input\_patch\_group\_tag\_key) | Instance tag key that places instances in a patch group: "Patch Group" or "PatchGroup" (required when instance metadata tags are enabled). | `string` | `"Patch Group"` | no |
| <a name="input_region"></a> [region](#input\_region) | AWS Region to deploy into (Commercial or GovCloud). | `string` | `"us-gov-west-1"` | no |
| <a name="input_schedule_timezone"></a> [schedule\_timezone](#input\_schedule\_timezone) | IANA time zone used to evaluate every maintenance window schedule. | `string` | `"America/New_York"` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to every resource through provider default\_tags. Replaces the<br/>individual applicationName/businessUnit/costCenterId/... variables from the<br/>previous version; put those keys here instead. | `map(string)` | `{}` | no |
| <a name="input_use_fips_endpoint"></a> [use\_fips\_endpoint](#input\_use\_fips\_endpoint) | Use FIPS 140-3 validated service endpoints. Leave true for GovCloud and FedRAMP workloads; FIPS endpoints exist only in US, GovCloud and Canada Regions. | `bool` | `true` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_cloudwatch_log_group_name"></a> [cloudwatch\_log\_group\_name](#output\_cloudwatch\_log\_group\_name) | CloudWatch Logs group receiving patching output, or null when disabled. |
| <a name="output_instance_patch_output_policy_json"></a> [instance\_patch\_output\_policy\_json](#output\_instance\_patch\_output\_policy\_json) | IAM policy JSON to attach to the EC2 instance role so SSM Agent can write patching output to CloudWatch Logs/S3. Empty statement list when both outputs are disabled. |
| <a name="output_kms_key_arn"></a> [kms\_key\_arn](#output\_kms\_key\_arn) | KMS key encrypting the patching log group, or null when CloudWatch output is disabled. |
| <a name="output_maintenance_window_ids"></a> [maintenance\_window\_ids](#output\_maintenance\_window\_ids) | Map of deployment key to its maintenance window IDs (install, and scan when enabled). |
| <a name="output_patch_baseline_ids"></a> [patch\_baseline\_ids](#output\_patch\_baseline\_ids) | Map of baseline key to patch baseline ID. |
| <a name="output_patch_group_tag_key"></a> [patch\_group\_tag\_key](#output\_patch\_group\_tag\_key) | Tag key instances must use to join a patch group. |
| <a name="output_patch_groups"></a> [patch\_groups](#output\_patch\_groups) | Map of deployment key to patch group name (the value instances must carry in the patch group tag). |
<!-- END_TF_DOCS -->

## License

MIT. See [LICENSE](LICENSE).
