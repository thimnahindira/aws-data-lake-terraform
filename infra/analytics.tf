# Athena: workgroup com limite de custo por consulta e consultas salvas.

resource "aws_athena_workgroup" "lake" {
  name          = local.name
  force_destroy = true

  configuration {
    enforce_workgroup_configuration    = true
    publish_cloudwatch_metrics_enabled = true
    bytes_scanned_cutoff_per_query     = var.athena_bytes_scanned_cutoff

    result_configuration {
      output_location = "s3://${module.athena_results.id}/results/"
      encryption_configuration {
        encryption_option = "SSE_S3"
      }
    }

    engine_version {
      selected_engine_version = "Athena engine version 3"
    }
  }
}

locals {
  db = aws_glue_catalog_database.lake.name
  named_queries = {
    "01-criar-view-clima-diario" = templatefile("${path.module}/../sql/01_view_clima_diario.sql", { db = local.db })
    "02-qualidade-do-dia"        = templatefile("${path.module}/../sql/02_qualidade_do_dia.sql", { db = local.db })
    "03-cidades-mais-chuvosas"   = templatefile("${path.module}/../sql/03_cidades_mais_chuvosas.sql", { db = local.db })
    "04-amplitude-termica"       = templatefile("${path.module}/../sql/04_amplitude_termica.sql", { db = local.db })
  }
}

resource "aws_athena_named_query" "this" {
  for_each  = local.named_queries
  name      = each.key
  workgroup = aws_athena_workgroup.lake.id
  database  = local.db
  query     = each.value
}
