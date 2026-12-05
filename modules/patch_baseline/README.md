# patch_baseline

See the root [README](../../README.md) for usage.

<!-- BEGIN_TF_DOCS -->
## Requirements

| Name | Version |
|------|---------|
| <a name="requirement_terraform"></a> [terraform](#requirement\_terraform) | >= 1.11.0 |
| <a name="requirement_aws"></a> [aws](#requirement\_aws) | >= 6.0.0, < 7.0.0 |

## Providers

| Name | Version |
|------|---------|
| <a name="provider_aws"></a> [aws](#provider\_aws) | >= 6.0.0, < 7.0.0 |

## Resources

| Name | Type |
|------|------|
| [aws_ssm_default_patch_baseline.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_default_patch_baseline) | resource |
| [aws_ssm_patch_baseline.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_patch_baseline) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_approval_rules"></a> [approval\_rules](#input\_approval\_rules) | Approval rules for the baseline (max 10). Each rule automatically gets a PRODUCT filter from var.products.<br/>- patch\_filters: map of filter key => values, e.g. { CLASSIFICATION = ["SecurityUpdates"] }. Max 4 keys (PRODUCT is added for you).<br/>- approve\_after\_days / approve\_until\_date: mutually exclusive auto-approval delay (defaults to 7 days).<br/>  Not supported for UBUNTU or DEBIAN; leave unset there.<br/>- compliance\_level: CRITICAL \| HIGH \| MEDIUM \| LOW \| INFORMATIONAL \| UNSPECIFIED.<br/>- enable\_non\_security: Linux only. | <pre>list(object({<br/>    patch_filters       = map(list(string))<br/>    approve_after_days  = optional(number)<br/>    approve_until_date  = optional(string)<br/>    compliance_level    = optional(string, "UNSPECIFIED")<br/>    enable_non_security = optional(bool, false)<br/>  }))</pre> | n/a | yes |
| <a name="input_name"></a> [name](#input\_name) | Name of the patch baseline. | `string` | n/a | yes |
| <a name="input_operating_system"></a> [operating\_system](#input\_operating\_system) | Operating system the baseline applies to (for example WINDOWS, REDHAT\_ENTERPRISE\_LINUX, AMAZON\_LINUX\_2023). | `string` | n/a | yes |
| <a name="input_products"></a> [products](#input\_products) | PRODUCT filter values added to every approval rule (for example ["WindowsServer2022"]). Check valid values with `aws ssm describe-patch-properties --operating-system <OS> --property PRODUCT`. | `list(string)` | n/a | yes |
| <a name="input_approved_patches"></a> [approved\_patches](#input\_approved\_patches) | Explicitly approved patch IDs (e.g. KB numbers), in addition to the approval rules. | `list(string)` | `[]` | no |
| <a name="input_approved_patches_compliance_level"></a> [approved\_patches\_compliance\_level](#input\_approved\_patches\_compliance\_level) | Compliance severity reported for explicitly approved patches that are missing. | `string` | `"HIGH"` | no |
| <a name="input_approved_patches_enable_non_security"></a> [approved\_patches\_enable\_non\_security](#input\_approved\_patches\_enable\_non\_security) | Linux only: allow non-security updates for explicitly approved patches. | `bool` | `false` | no |
| <a name="input_available_security_updates_compliance_status"></a> [available\_security\_updates\_compliance\_status](#input\_available\_security\_updates\_compliance\_status) | Windows only: compliance status for security updates that are available but not approved by this baseline. Ignored for other operating systems. | `string` | `"NON_COMPLIANT"` | no |
| <a name="input_description"></a> [description](#input\_description) | Description of the patch baseline. | `string` | `null` | no |
| <a name="input_rejected_patches"></a> [rejected\_patches](#input\_rejected\_patches) | Patch IDs that must never be installed. | `list(string)` | `[]` | no |
| <a name="input_rejected_patches_action"></a> [rejected\_patches\_action](#input\_rejected\_patches\_action) | BLOCK prevents rejected patches from installing even as dependencies; ALLOW\_AS\_DEPENDENCY permits them only as dependencies. | `string` | `"BLOCK"` | no |
| <a name="input_set_as_default"></a> [set\_as\_default](#input\_set\_as\_default) | Register this baseline as the default baseline for its operating system in this account and Region (applies to nodes not in any patch group). | `bool` | `false` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the patch baseline (merged with provider default\_tags). | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_arn"></a> [arn](#output\_arn) | ARN of the patch baseline. |
| <a name="output_id"></a> [id](#output\_id) | ID (pb-*) of the patch baseline. |
| <a name="output_name"></a> [name](#output\_name) | Name of the patch baseline. |
| <a name="output_operating_system"></a> [operating\_system](#output\_operating\_system) | Operating system of the patch baseline. |
<!-- END_TF_DOCS -->
