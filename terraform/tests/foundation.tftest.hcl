mock_provider "aws" {
  mock_data "aws_partition" {
    defaults = { partition = "aws" }
  }

  mock_data "aws_ami" {
    defaults = { id = "ami-0123456789abcdef0" }
  }
}

variables {
  aws_account_id        = "123456789012"
  owner                 = "test-owner"
  expires_on            = "2027-01-01"
  ubuntu_ami_id         = "ami-0123456789abcdef0"
  docker_engine_version = "5:29.10.1-1~ubuntu.24.04~noble"
  compose_version       = "5.8.0-1~ubuntu.24.04~noble"
  buildx_version        = "0.39.1-1~ubuntu.24.04~noble"
  containerd_version    = "2.4.2-4~ubuntu.24.04~noble"
}

run "default_lab_scope" {
  command = plan

  assert {
    condition     = output.region == "eu-west-1" && output.athena_workgroup == "security-data-platform-lab"
    error_message = "The default workgroup must use the named lab in Ireland."
  }

  assert {
    condition = output.bucket_names == {
      athena = "security-data-platform-lab-athena-123456789012-eu-west-1"
      data   = "security-data-platform-lab-data-123456789012-eu-west-1"
    }
    error_message = "Data and query results must use separate account- and region-scoped buckets."
  }

  assert {
    condition     = output.budget_name == null
    error_message = "The budget must be opt-in."
  }
}

run "opt_in_budget" {
  command = plan

  variables {
    budget_email = "lab-owner@example.com"
  }

  assert {
    condition     = output.budget_name == "security-data-platform-lab-eu-west-1-monthly"
    error_message = "The optional budget must be scoped to this lab and region."
  }
}
