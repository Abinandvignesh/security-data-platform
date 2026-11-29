variable "aws_region" {
  type    = string
  default = "eu-west-1"
}

variable "aws_account_id" {
  description = "Expected account. The AWS provider refuses credentials for any other account."
  type        = string
  validation {
    condition     = can(regex("^[0-9]{12}$", var.aws_account_id))
    error_message = "Specify the verified 12-digit AWS account ID."
  }
}

variable "project_name" {
  type    = string
  default = "security-data-platform"
  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{0,23}[a-z0-9]$", var.project_name))
    error_message = "Use 2–25 lowercase letters, digits or hyphens, starting with a letter and ending with a letter or digit."
  }
}

variable "environment" {
  type    = string
  default = "lab"
  validation {
    condition     = can(regex("^[a-z][a-z0-9]{0,7}$", var.environment))
    error_message = "Use 1–8 lowercase letters or digits, starting with a letter."
  }
}

variable "owner" {
  type = string
}

variable "expires_on" {
  description = "Review date in YYYY-MM-DD format. This tag does not delete resources."
  type        = string
  validation {
    condition     = can(formatdate("YYYY-MM-DD", "${var.expires_on}T00:00:00Z"))
    error_message = "Specify a valid date in YYYY-MM-DD format."
  }
}

variable "vpc_cidr" {
  type    = string
  default = "10.42.0.0/16"
}

variable "subnet_cidr" {
  type    = string
  default = "10.42.1.0/24"
}

variable "instance_type" {
  description = "An amd64 EC2 type compatible with the selected Ubuntu AMI."
  type        = string
  default     = "t3.xlarge"
}

variable "root_volume_size_gib" {
  type    = number
  default = 50
  validation {
    condition     = var.root_volume_size_gib >= 20 && floor(var.root_volume_size_gib) == var.root_volume_size_gib
    error_message = "Use a whole number of GiB, at least 20."
  }
}

variable "ubuntu_ami_id" {
  description = "Pinned Canonical Ubuntu 24.04 amd64 AMI ID for the selected region."
  type        = string
  validation {
    condition     = can(regex("^ami-[0-9a-f]{17}$", var.ubuntu_ami_id))
    error_message = "Specify a verified regional AMI ID."
  }
}

variable "docker_engine_version" {
  description = "Exact Debian package version for docker-ce and docker-ce-cli."
  type        = string
  validation {
    condition     = can(regex("^[0-9][0-9a-zA-Z.:+~_-]*$", var.docker_engine_version))
    error_message = "Use an exact Docker Engine Debian package version."
  }
}

variable "compose_version" {
  description = "Exact Debian package version for docker-compose-plugin."
  type        = string
  validation {
    condition     = can(regex("^[0-9][0-9a-zA-Z.:+~_-]*$", var.compose_version))
    error_message = "Use an exact Compose Debian package version."
  }
}

variable "containerd_version" {
  description = "Exact Debian package version for containerd.io."
  type        = string
  validation {
    condition     = can(regex("^[0-9][0-9a-zA-Z.:+~_-]*$", var.containerd_version))
    error_message = "Use an exact containerd Debian package version."
  }
}

variable "buildx_version" {
  description = "Exact Debian package version for docker-buildx-plugin."
  type        = string
  validation {
    condition     = can(regex("^[0-9][0-9a-zA-Z.:+~_-]*$", var.buildx_version))
    error_message = "Use an exact Buildx Debian package version."
  }
}

variable "budget_email" {
  description = "Optional approved recipient for lab account budget alerts."
  type        = string
  default     = null
  validation {
    condition     = var.budget_email == null ? true : can(regex("^[^ @]+@[^ @]+[.][^ @]+$", var.budget_email))
    error_message = "Specify a valid email address or null."
  }
}

variable "monthly_budget_usd" {
  type    = number
  default = 40
  validation {
    condition     = var.monthly_budget_usd > 0
    error_message = "Budget must be greater than zero."
  }
}
