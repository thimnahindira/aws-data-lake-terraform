# Step Functions orquestra: ingestão -> Glue -> checagem de qualidade no Athena.
# O EventBridge Scheduler dispara a máquina de estados todo dia.

resource "aws_cloudwatch_log_group" "pipeline" {
  name              = "/aws/vendedlogs/states/${local.name}-pipeline"
  retention_in_days = 14
}

resource "aws_sfn_state_machine" "pipeline" {
  name     = "${local.name}-pipeline"
  role_arn = aws_iam_role.sfn.arn

  definition = templatefile("${path.module}/states/pipeline.asl.json", {
    lambda_arn        = aws_lambda_function.ingestion.arn
    glue_job_name     = aws_glue_job.curate.name
    athena_workgroup  = aws_athena_workgroup.lake.name
    database          = aws_glue_catalog_database.lake.name
    min_expected_rows = var.min_expected_rows
    sns_topic_arn     = aws_sns_topic.alerts.arn
  })

  logging_configuration {
    log_destination        = "${aws_cloudwatch_log_group.pipeline.arn}:*"
    include_execution_data = true
    level                  = "ERROR"
  }
}

resource "aws_scheduler_schedule" "daily" {
  name                         = "${local.name}-daily"
  schedule_expression          = var.schedule_expression
  schedule_expression_timezone = "America/Sao_Paulo"
  state                        = var.schedule_enabled ? "ENABLED" : "DISABLED"

  flexible_time_window {
    mode = "OFF"
  }

  target {
    arn      = aws_sfn_state_machine.pipeline.arn
    role_arn = aws_iam_role.scheduler.arn
    input    = jsonencode({})
  }
}
