# Glue: catálogo de dados e job PySpark que gera a camada curated em Parquet.

resource "aws_s3_object" "glue_script" {
  bucket = module.artifacts.id
  key    = "glue/curate_weather.py"
  source = "${path.module}/../src/glue/curate_weather.py"
  etag   = filemd5("${path.module}/../src/glue/curate_weather.py")
}

resource "aws_cloudwatch_log_group" "glue" {
  name              = "/aws-glue/jobs/${local.name}"
  retention_in_days = 14
}

resource "aws_glue_job" "curate" {
  name              = "${local.name}-curate-weather"
  role_arn          = aws_iam_role.glue.arn
  glue_version      = "5.0"
  worker_type       = "G.1X"
  number_of_workers = var.glue_workers
  timeout           = 30

  command {
    name            = "glueetl"
    script_location = "s3://${module.artifacts.id}/${aws_s3_object.glue_script.key}"
    python_version  = "3"
  }

  default_arguments = {
    "--raw_path"                         = "s3://${module.raw.id}/open_meteo"
    "--curated_path"                     = "s3://${module.curated.id}/weather_hourly"
    "--rejected_path"                    = "s3://${module.curated.id}/rejected/weather_hourly"
    "--continuous-log-logGroup"          = aws_cloudwatch_log_group.glue.name
    "--enable-continuous-cloudwatch-log" = "true"
    "--enable-metrics"                   = "true"
    "--job-language"                     = "python"
  }

  execution_property {
    max_concurrent_runs = 1
  }
}

resource "aws_glue_catalog_database" "lake" {
  name        = replace("${local.name}_lake", "-", "_")
  description = "Data lake de clima (estudo): camada curated."
}

# Tabela com partition projection: o Athena calcula as partições sozinho, sem crawler
# e sem MSCK REPAIR. Menos peças, menos custo, nada para esquecer de rodar.
resource "aws_glue_catalog_table" "weather_hourly" {
  name          = "weather_hourly"
  database_name = aws_glue_catalog_database.lake.name
  table_type    = "EXTERNAL_TABLE"
  description   = "Clima por cidade e hora (Open-Meteo), Parquet particionado por dt e city."

  parameters = {
    "classification"              = "parquet"
    "projection.enabled"          = "true"
    "projection.dt.type"          = "date"
    "projection.dt.format"        = "yyyy-MM-dd"
    "projection.dt.range"         = "2025-01-01,NOW"
    "projection.dt.interval"      = "1"
    "projection.dt.interval.unit" = "DAYS"
    "projection.city.type"        = "enum"
    "projection.city.values"      = join(",", local.cities)
    "storage.location.template"   = "s3://${module.curated.id}/weather_hourly/dt=$${dt}/city=$${city}"
    "parquet.compression"         = "SNAPPY"
  }

  partition_keys {
    name = "dt"
    type = "string"
  }
  partition_keys {
    name = "city"
    type = "string"
  }

  storage_descriptor {
    location      = "s3://${module.curated.id}/weather_hourly/"
    input_format  = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetInputFormat"
    output_format = "org.apache.hadoop.hive.ql.io.parquet.MapredParquetOutputFormat"

    ser_de_info {
      serialization_library = "org.apache.hadoop.hive.ql.io.parquet.serde.ParquetHiveSerDe"
    }

    columns {
      name    = "latitude"
      type    = "double"
      comment = "Latitude da cidade"
    }
    columns {
      name    = "longitude"
      type    = "double"
      comment = "Longitude da cidade"
    }
    columns {
      name    = "hora_local"
      type    = "timestamp"
      comment = "Hora no fuso America/Sao_Paulo"
    }
    columns {
      name    = "temperatura_c"
      type    = "double"
      comment = "Temperatura a 2 m (°C)"
    }
    columns {
      name    = "umidade_pct"
      type    = "double"
      comment = "Umidade relativa (%)"
    }
    columns {
      name    = "precipitacao_mm"
      type    = "double"
      comment = "Precipitação na hora (mm)"
    }
    columns {
      name    = "vento_kmh"
      type    = "double"
      comment = "Vento a 10 m (km/h)"
    }
  }
}
