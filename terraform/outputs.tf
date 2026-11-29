output "region" {
  value = var.aws_region
}

output "instance_id" {
  value = module.compute.instance_id
}

output "security_group_id" {
  value = module.compute.security_group_id
}

output "bucket_names" {
  value = module.lakehouse.bucket_names
}

output "glue_database" {
  value = module.lakehouse.glue_database
}

output "athena_workgroup" {
  value = module.lakehouse.athena_workgroup
}

output "budget_name" {
  value = one(module.cost_controls[*].name)
}
