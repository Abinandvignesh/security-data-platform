variable "name" { type = string }
variable "region" { type = string }
variable "account_id" { type = string }

data "aws_partition" "current" {}

resource "aws_s3_bucket" "lab" {
  for_each      = toset(["data", "athena"])
  bucket        = "${var.name}-${each.key}-${var.account_id}-${var.region}"
  force_destroy = false
}

resource "aws_s3_bucket_public_access_block" "lab" {
  for_each                = aws_s3_bucket.lab
  bucket                  = each.value.id
  block_public_acls       = true
  ignore_public_acls      = true
  block_public_policy     = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "lab" {
  for_each = aws_s3_bucket.lab
  bucket   = each.value.id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_policy" "tls" {
  for_each   = aws_s3_bucket.lab
  bucket     = each.value.id
  depends_on = [aws_s3_bucket_public_access_block.lab]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Deny"
      Principal = "*"
      Action    = "s3:*"
      Resource  = [each.value.arn, "${each.value.arn}/*"]
      Condition = { Bool = { "aws:SecureTransport" = "false" } }
    }]
  })
}

resource "aws_glue_catalog_database" "lab" {
  name         = replace(var.name, "-", "_")
  location_uri = "s3://${aws_s3_bucket.lab["data"].bucket}/warehouse/"
}

resource "aws_athena_workgroup" "lab" {
  name          = var.name
  force_destroy = false
  configuration {
    enforce_workgroup_configuration    = true
    publish_cloudwatch_metrics_enabled = true
    bytes_scanned_cutoff_per_query     = 1073741824
    engine_version {
      selected_engine_version = "Athena engine version 3"
    }
    result_configuration {
      output_location       = "s3://${aws_s3_bucket.lab["athena"].bucket}/results/"
      expected_bucket_owner = var.account_id
      encryption_configuration {
        encryption_option = "SSE_S3"
      }
    }
  }
}

output "bucket_names" {
  value = { for key, bucket in aws_s3_bucket.lab : key => bucket.bucket }
}

output "bucket_arns" {
  value      = { for key, bucket in aws_s3_bucket.lab : key => bucket.arn }
  depends_on = [aws_s3_bucket_policy.tls, aws_s3_bucket_server_side_encryption_configuration.lab]
}

output "glue_arns" {
  value = {
    catalog  = "arn:${data.aws_partition.current.partition}:glue:${var.region}:${var.account_id}:catalog"
    database = aws_glue_catalog_database.lab.arn
    tables   = "arn:${data.aws_partition.current.partition}:glue:${var.region}:${var.account_id}:table/${aws_glue_catalog_database.lab.name}/*"
  }
}

output "glue_database" {
  value = aws_glue_catalog_database.lab.name
}

output "athena_workgroup" {
  value = aws_athena_workgroup.lab.name
}
