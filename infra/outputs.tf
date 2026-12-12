output "raw_bucket" {
  value = module.raw.id
}

output "curated_bucket" {
  value = module.curated.id
}

output "state_machine_arn" {
  value = aws_sfn_state_machine.pipeline.arn
}

output "athena_workgroup" {
  value = aws_athena_workgroup.lake.name
}

output "glue_database" {
  value = aws_glue_catalog_database.lake.name
}

output "run_pipeline_command" {
  description = "Comando para disparar o pipeline manualmente para uma data."
  value       = "aws stepfunctions start-execution --state-machine-arn ${aws_sfn_state_machine.pipeline.arn} --input '{\"dt\":\"2026-12-01\"}'"
}
