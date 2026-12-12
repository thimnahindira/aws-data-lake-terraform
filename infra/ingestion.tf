# Lambda que chama a API do Open-Meteo e grava o JSON bruto na camada raw.

data "archive_file" "ingestion" {
  type        = "zip"
  source_file = "${path.module}/../src/ingestion/handler.py"
  output_path = "${path.module}/.build/ingestion.zip"
}

resource "aws_cloudwatch_log_group" "ingestion" {
  name              = "/aws/lambda/${local.name}-ingestion"
  retention_in_days = 14
}

resource "aws_lambda_function" "ingestion" {
  function_name    = "${local.name}-ingestion"
  role             = aws_iam_role.ingestion.arn
  runtime          = "python3.12"
  handler          = "handler.lambda_handler"
  filename         = data.archive_file.ingestion.output_path
  source_code_hash = data.archive_file.ingestion.output_base64sha256
  timeout          = 120
  memory_size      = 256

  environment {
    variables = {
      RAW_BUCKET = module.raw.id
    }
  }

  depends_on = [aws_cloudwatch_log_group.ingestion]
}
