data "aws_partition" "current" {}
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_service_principal" "logs" {
  service_name = "logs"
}

locals {
  partition      = data.aws_partition.current.partition
  account_id     = data.aws_caller_identity.current.account_id
  region         = data.aws_region.current.region
  create_kms_key = var.enable_cloudwatch_output && var.kms_key_arn == null
  log_group_name = coalesce(var.log_group_name, "/aws/ssm/${var.name_prefix}/patching")
  log_group_arn  = "arn:${local.partition}:logs:${local.region}:${local.account_id}:log-group:${local.log_group_name}"
  kms_key_arn    = local.create_kms_key ? aws_kms_key.this[0].arn : var.kms_key_arn
}

data "aws_iam_policy_document" "kms" {
  count = local.create_kms_key ? 1 : 0

  # Key policies must use Resource "*" (it refers to the key itself).
  #checkov:skip=CKV_AWS_109:Key policy - "*" resource is the key itself; account-root admin statement is AWS's default and required to avoid an unmanageable key.
  #checkov:skip=CKV_AWS_111:Key policy - "*" resource is the key itself.
  #checkov:skip=CKV_AWS_356:Key policy - "*" resource is the key itself.
  statement {
    sid       = "EnableAccountAdministration"
    effect    = "Allow"
    actions   = ["kms:*"]
    resources = ["*"]

    principals {
      type        = "AWS"
      identifiers = ["arn:${local.partition}:iam::${local.account_id}:root"]
    }
  }

  statement {
    sid    = "AllowCloudWatchLogsForPatchingLogGroup"
    effect = "Allow"
    actions = [
      "kms:Encrypt*",
      "kms:Decrypt*",
      "kms:ReEncrypt*",
      "kms:GenerateDataKey*",
      "kms:Describe*",
    ]
    resources = ["*"]

    principals {
      type        = "Service"
      identifiers = [data.aws_service_principal.logs.name]
    }

    condition {
      test     = "ArnEquals"
      variable = "kms:EncryptionContext:aws:logs:arn"
      values   = [local.log_group_arn]
    }
  }
}

resource "aws_kms_key" "this" {
  count = local.create_kms_key ? 1 : 0

  description             = "Encrypts SSM patching Run Command output in ${local.log_group_name}"
  enable_key_rotation     = true
  deletion_window_in_days = var.kms_deletion_window_in_days
  policy                  = data.aws_iam_policy_document.kms[0].json

  tags = var.tags
}

resource "aws_kms_alias" "this" {
  count = local.create_kms_key ? 1 : 0

  name          = "alias/${var.name_prefix}-ssm-patching-logs"
  target_key_id = aws_kms_key.this[0].key_id
}

resource "aws_cloudwatch_log_group" "this" {
  count = var.enable_cloudwatch_output ? 1 : 0

  name              = local.log_group_name
  retention_in_days = var.log_retention_days
  kms_key_id        = local.kms_key_arn

  tags = var.tags
}

# Run Command output is written to CloudWatch Logs (and S3) by SSM Agent using
# the *instance's* role, not the maintenance window's role. Attach this policy
# to the instance profile role alongside AmazonSSMManagedInstanceCore.
data "aws_iam_policy_document" "instance_patch_output" {
  dynamic "statement" {
    for_each = var.enable_cloudwatch_output ? [1] : []

    content {
      sid    = "WritePatchingOutputToCloudWatch"
      effect = "Allow"
      actions = [
        "logs:CreateLogStream",
        "logs:DescribeLogStreams",
        "logs:PutLogEvents",
      ]
      resources = [
        local.log_group_arn,
        "${local.log_group_arn}:log-stream:*",
      ]
    }
  }

  dynamic "statement" {
    for_each = var.enable_cloudwatch_output ? [1] : []

    content {
      sid       = "DescribeLogGroupsForPatchingOutput"
      effect    = "Allow"
      actions   = ["logs:DescribeLogGroups"]
      resources = ["arn:${local.partition}:logs:${local.region}:${local.account_id}:log-group:*"]
    }
  }

  dynamic "statement" {
    for_each = var.output_s3_bucket_name == null ? [] : [var.output_s3_bucket_name]

    content {
      sid       = "WritePatchingOutputToS3"
      effect    = "Allow"
      actions   = ["s3:PutObject"]
      resources = ["arn:${local.partition}:s3:::${statement.value}/${var.output_s3_key_prefix}/*"]
    }
  }
}
