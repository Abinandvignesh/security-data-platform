provider "aws" {
  region              = var.aws_region
  allowed_account_ids = [var.aws_account_id]

  default_tags {
    tags = {
      Project     = var.project_name
      Environment = var.environment
      LabScope    = "${local.name}-${var.aws_region}"
      Owner       = var.owner
      ExpiresOn   = var.expires_on
      ManagedBy   = "terraform"
    }
  }
}

locals {
  name = "${var.project_name}-${var.environment}"
}

module "network" {
  source      = "./modules/network"
  name        = local.name
  region      = var.aws_region
  vpc_cidr    = var.vpc_cidr
  subnet_cidr = var.subnet_cidr
}

module "lakehouse" {
  source     = "./modules/lakehouse"
  name       = local.name
  region     = var.aws_region
  account_id = var.aws_account_id
}

module "compute" {
  source                = "./modules/compute"
  name                  = local.name
  region                = var.aws_region
  vpc_id                = module.network.vpc_id
  subnet_id             = module.network.ready_subnet_id
  instance_type         = var.instance_type
  root_volume_size_gib  = var.root_volume_size_gib
  ubuntu_ami_id         = var.ubuntu_ami_id
  data_bucket_arn       = module.lakehouse.bucket_arns["data"]
  glue_arns             = module.lakehouse.glue_arns
  docker_engine_version = var.docker_engine_version
  compose_version       = var.compose_version
  buildx_version        = var.buildx_version
  containerd_version    = var.containerd_version
}

module "cost_controls" {
  count       = var.budget_email == null ? 0 : 1
  source      = "./modules/cost-controls"
  name        = local.name
  region      = var.aws_region
  monthly_usd = var.monthly_budget_usd
  email       = var.budget_email
}
