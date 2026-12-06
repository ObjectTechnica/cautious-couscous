# patch_deployment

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
| [aws_ssm_maintenance_window.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_maintenance_window) | resource |
| [aws_ssm_maintenance_window_target.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_maintenance_window_target) | resource |
| [aws_ssm_maintenance_window_task.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_maintenance_window_task) | resource |
| [aws_ssm_patch_group.this](https://registry.terraform.io/providers/hashicorp/aws/latest/docs/resources/ssm_patch_group) | resource |

## Inputs

| Name | Description | Type | Default | Required |
|------|-------------|------|---------|:--------:|
| <a name="input_name"></a> [name](#input\_name) | Name of the patching maintenance window. Also used as the prefix for the target, task and optional scan window. | `string` | n/a | yes |
| <a name="input_patch_baseline_id"></a> [patch\_baseline\_id](#input\_patch\_baseline\_id) | ID of the patch baseline to register for the patch group (output `id` of the patch\_baseline module). | `string` | n/a | yes |
| <a name="input_patch_group_name"></a> [patch\_group\_name](#input\_patch\_group\_name) | Patch group name. Instances join the group by carrying the tag `<target_tag_key>=<patch_group_name>`. | `string` | n/a | yes |
| <a name="input_schedule"></a> [schedule](#input\_schedule) | cron() or rate() expression for the install window, e.g. "cron(0 19 ? * TUE#2 *)" for 19:00 on the second Tuesday. | `string` | n/a | yes |
| <a name="input_cloudwatch_log_group_name"></a> [cloudwatch\_log\_group\_name](#input\_cloudwatch\_log\_group\_name) | Existing CloudWatch Logs group that receives Run Command output (should be KMS-encrypted with defined retention). null disables CloudWatch output. Instances' role needs permission to write to it. | `string` | `null` | no |
| <a name="input_cutoff"></a> [cutoff](#input\_cutoff) | Hours before the end of the window when no new tasks are started. Must be less than duration. | `number` | `1` | no |
| <a name="input_description"></a> [description](#input\_description) | Description used on the maintenance window, target and task. | `string` | `null` | no |
| <a name="input_duration"></a> [duration](#input\_duration) | Length of the maintenance window in hours (1-24). | `number` | `5` | no |
| <a name="input_enabled"></a> [enabled](#input\_enabled) | Whether the maintenance window(s) are enabled. | `bool` | `true` | no |
| <a name="input_max_concurrency"></a> [max\_concurrency](#input\_max\_concurrency) | Maximum targets patched in parallel: a number or a percentage (e.g. "25%"). | `string` | `"25%"` | no |
| <a name="input_max_errors"></a> [max\_errors](#input\_max\_errors) | Errors allowed before the task stops being sent to new targets: a number or a percentage (e.g. "10%"). | `string` | `"10%"` | no |
| <a name="input_operation"></a> [operation](#input\_operation) | AWS-RunPatchBaseline Operation for the main task: Install or Scan. | `string` | `"Install"` | no |
| <a name="input_output_s3_bucket_name"></a> [output\_s3\_bucket\_name](#input\_output\_s3\_bucket\_name) | Optional S3 bucket for Run Command output. null disables S3 output. | `string` | `null` | no |
| <a name="input_output_s3_key_prefix"></a> [output\_s3\_key\_prefix](#input\_output\_s3\_key\_prefix) | Key prefix for Run Command output in output\_s3\_bucket\_name. | `string` | `"ssm/patching"` | no |
| <a name="input_reboot_option"></a> [reboot\_option](#input\_reboot\_option) | AWS-RunPatchBaseline RebootOption: RebootIfNeeded or NoReboot. NoReboot leaves nodes in a pending-reboot (non-compliant) state until rebooted. | `string` | `"RebootIfNeeded"` | no |
| <a name="input_scan_schedule"></a> [scan\_schedule](#input\_scan\_schedule) | Optional cron()/rate() expression for a separate Scan-only window that refreshes patch compliance data between install windows (e.g. "cron(0 6 ? * * *)" daily). null disables it. | `string` | `null` | no |
| <a name="input_schedule_offset"></a> [schedule\_offset](#input\_schedule\_offset) | Days (1-6) to wait after the cron date before running. Only valid with cron() schedules. null = no offset. | `number` | `null` | no |
| <a name="input_schedule_timezone"></a> [schedule\_timezone](#input\_schedule\_timezone) | IANA time zone the schedule is evaluated in (e.g. America/New\_York). Defaults to UTC. | `string` | `"UTC"` | no |
| <a name="input_tags"></a> [tags](#input\_tags) | Tags applied to the maintenance window(s) (merged with provider default\_tags). | `map(string)` | `{}` | no |
| <a name="input_target_tag_key"></a> [target\_tag\_key](#input\_target\_tag\_key) | Instance tag key that identifies the patch group. AWS accepts only "Patch Group" or "PatchGroup"; use "PatchGroup" when tags in instance metadata (IMDS) are enabled, because that setting disallows spaces in tag keys. | `string` | `"Patch Group"` | no |

## Outputs

| Name | Description |
|------|-------------|
| <a name="output_maintenance_window_id"></a> [maintenance\_window\_id](#output\_maintenance\_window\_id) | ID of the install (primary) maintenance window. |
| <a name="output_maintenance_window_ids"></a> [maintenance\_window\_ids](#output\_maintenance\_window\_ids) | Map of window key (install, scan) to maintenance window ID. |
| <a name="output_maintenance_window_task_ids"></a> [maintenance\_window\_task\_ids](#output\_maintenance\_window\_task\_ids) | Map of window key (install, scan) to maintenance window task ID. |
| <a name="output_patch_group"></a> [patch\_group](#output\_patch\_group) | Patch group name registered against the baseline. |
| <a name="output_scan_maintenance_window_id"></a> [scan\_maintenance\_window\_id](#output\_scan\_maintenance\_window\_id) | ID of the scan-only maintenance window, or null when scan\_schedule is not set. |
<!-- END_TF_DOCS -->
