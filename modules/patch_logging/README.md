# patch_logging

KMS-encrypted CloudWatch Logs group for SSM patching Run Command output, plus a least-privilege IAM policy document for the instance role. See the root [README](../../README.md) for usage.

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
| [aws_cloudwatch_log_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/cloudwatch_log_group) | resource |
| [aws_kms_alias.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_alias) | resource |
| [aws_kms_key.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/kms_key) | resource |
| [aws_caller_identity.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/caller_identity) | data source |
| [aws_iam_policy_document.instance_patch_output](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_iam_policy_document.kms](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/iam_policy_document) | data source |
| [aws_partition.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/partition) | data source |
| [aws_region.current](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/region) | data source |
| [aws_service_principal.logs](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/data-sources/service_principal) | data source |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_name_prefix"></a> [name\_prefix](#input\_name\_prefix) | Prefix used in the log group name and KMS alias. | `string` | n/a | yes |
| <a name="input_enable_cloudwatch_output"></a> [enable\_cloudwatch\_output](#input\_enable\_cloudwatch\_output) | Create the encrypted CloudWatch Logs group (and KMS key, unless kms\_key\_arn is set). | `bool` | `true` | no |
| <a name="input_kms_deletion_window_in_days"></a> [kms\_deletion\_window\_in\_days](#input\_kms\_deletion\_window\_in\_days) | Waiting period before a created KMS key is deleted. | `number` | `30` | no |
| <a name="input_kms_key_arn"></a> [kms\_key\_arn](#input\_kms\_key\_arn) | Existing customer managed KMS key ARN for the log group. null creates a dedicated key with rotation enabled. An existing key's policy must allow the CloudWatch Logs service principal. | `string` | `null` | no |
| <a name="input_log_group_name"></a> [log\_group\_name](#input\_log\_group\_name) | Log group name. null uses /aws/ssm/<name\_prefix>/patching. | `string` | `null` | no |
| <a name="input_log_retention_days"></a> [log\_retention\_days](#input\_log\_retention\_days) | Retention for the log group. 365+ days supports common audit retention (e.g. NIST 800-53 AU-11). | `number` | `365` | no |
| <a name="input_output_s3_bucket_name"></a> [output\_s3\_bucket\_name](#input\_output\_s3\_bucket\_name) | Optional S3 bucket that receives Run Command output. When set, the instance policy grants s3:PutObject under output\_s3\_key\_prefix. | `string` | `null` | no |
| <a name="input_output_s3_key_prefix"></a> [output\_s3\_key\_prefix](#input\_output\_s3\_key\_prefix) | Key prefix for S3 output. Must match the patch\_deployment module's output\_s3\_key\_prefix. | `string` | `"ssm/patching"` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the KMS key and log group (merged with provider default\_tags). | `map(string)` | `{}` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_instance_policy_json"></a> [instance\_policy\_json](#output\_instance\_policy\_json) | IAM policy JSON for the EC2 instance role so SSM Agent can write patching output to CloudWatch Logs/S3. Has no statements when both outputs are disabled. |
| <a name="output_kms_key_arn"></a> [kms\_key\_arn](#output\_kms\_key\_arn) | KMS key encrypting the log group (created or supplied), or null when CloudWatch output is disabled. |
| <a name="output_log_group_arn"></a> [log\_group\_arn](#output\_log\_group\_arn) | ARN of the patching log group, or null when CloudWatch output is disabled. |
| <a name="output_log_group_name"></a> [log\_group\_name](#output\_log\_group\_name) | Name of the patching log group, or null when CloudWatch output is disabled. |
<!-- END_TF_DOCS -->
