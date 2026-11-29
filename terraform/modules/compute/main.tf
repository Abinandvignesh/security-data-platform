variable "name" { type = string }
variable "region" { type = string }
variable "vpc_id" { type = string }
variable "subnet_id" { type = string }
variable "instance_type" { type = string }
variable "root_volume_size_gib" { type = number }
variable "ubuntu_ami_id" { type = string }
variable "data_bucket_arn" { type = string }
variable "glue_arns" { type = object({ catalog = string, database = string, tables = string }) }
variable "docker_engine_version" { type = string }
variable "compose_version" { type = string }
variable "buildx_version" { type = string }
variable "containerd_version" { type = string }

data "aws_partition" "current" {}

data "aws_ami" "ubuntu" {
  owners = ["099720109477"]

  filter {
    name   = "image-id"
    values = [var.ubuntu_ami_id]
  }

  filter {
    name   = "name"
    values = ["ubuntu/images/hvm-ssd-gp3/ubuntu-noble-24.04-amd64-server-*"]
  }

  filter {
    name   = "state"
    values = ["available"]
  }
}

resource "aws_security_group" "lab" {
  name        = var.name
  description = "SSM-managed lab host with HTTPS egress"
  vpc_id      = var.vpc_id
}

resource "aws_vpc_security_group_egress_rule" "https" {
  security_group_id = aws_security_group.lab.id
  description       = "SSM, registries, package repositories and regional AWS APIs"
  cidr_ipv4         = "0.0.0.0/0"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
}

resource "aws_iam_role" "lab" {
  name = "${var.name}-${var.region}-host"
  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Action    = "sts:AssumeRole"
      Principal = { Service = "ec2.amazonaws.com" }
    }]
  })
}

resource "aws_iam_role_policy_attachment" "ssm" {
  role       = aws_iam_role.lab.name
  policy_arn = "arn:${data.aws_partition.current.partition}:iam::aws:policy/AmazonSSMManagedInstanceCore"
}

resource "aws_iam_role_policy" "lakehouse" {
  name = "lakehouse"
  role = aws_iam_role.lab.id
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect   = "Allow"
        Action   = ["s3:GetBucketLocation", "s3:ListBucketMultipartUploads"]
        Resource = var.data_bucket_arn
      },
      {
        Effect   = "Allow"
        Action   = "s3:ListBucket"
        Resource = var.data_bucket_arn
        Condition = {
          StringLike = { "s3:prefix" = ["warehouse", "warehouse/*", "checkpoints", "checkpoints/*"] }
        }
      },
      {
        Effect   = "Allow"
        Action   = ["s3:GetObject", "s3:PutObject", "s3:DeleteObject", "s3:AbortMultipartUpload", "s3:ListMultipartUploadParts"]
        Resource = ["${var.data_bucket_arn}/warehouse/*", "${var.data_bucket_arn}/checkpoints/*"]
      },
      {
        Effect   = "Allow"
        Action   = ["glue:GetDatabase", "glue:GetTable", "glue:GetTables", "glue:CreateTable", "glue:UpdateTable"]
        Resource = [var.glue_arns.catalog, var.glue_arns.database, var.glue_arns.tables]
      }
    ]
  })
}

resource "aws_iam_instance_profile" "lab" {
  name = aws_iam_role.lab.name
  role = aws_iam_role.lab.name
}

resource "aws_instance" "lab" {
  ami                         = data.aws_ami.ubuntu.id
  instance_type               = var.instance_type
  subnet_id                   = var.subnet_id
  associate_public_ip_address = true
  vpc_security_group_ids      = [aws_security_group.lab.id]
  iam_instance_profile        = aws_iam_instance_profile.lab.name
  user_data_replace_on_change = true

  user_data = templatefile("${path.module}/bootstrap.sh.tftpl", {
    docker_engine_version = var.docker_engine_version
    compose_version       = var.compose_version
    buildx_version        = var.buildx_version
    containerd_version    = var.containerd_version
    compose_config_base64 = filebase64("${path.module}/../../../docker-compose.yaml")
  })

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required"
    http_put_response_hop_limit = 2
  }

  dynamic "credit_specification" {
    for_each = can(regex("^t(2|3|3a)\\.", var.instance_type)) ? [1] : []
    content {
      cpu_credits = "standard"
    }
  }

  root_block_device {
    volume_type           = "gp3"
    volume_size           = var.root_volume_size_gib
    encrypted             = true
    delete_on_termination = true
  }

  tags        = { Name = var.name }
  volume_tags = { Name = "${var.name}-root" }
  depends_on = [
    aws_iam_role_policy_attachment.ssm,
    aws_iam_role_policy.lakehouse,
    aws_vpc_security_group_egress_rule.https,
  ]
}

output "instance_id" {
  value = aws_instance.lab.id
}

output "security_group_id" {
  value = aws_security_group.lab.id
}
