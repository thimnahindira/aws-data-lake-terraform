# Três camadas + resultados do Athena + artefatos (scripts do Glue).

module "raw" {
  source        = "./modules/s3_bucket"
  name          = "${local.bucket_prefix}-raw"
  versioning    = true
  force_destroy = var.env == "dev"
  lifecycle_rules = [{
    id     = "raw-para-camadas-frias"
    prefix = "open_meteo/"
    transitions = [
      { days = 30, storage_class = "STANDARD_IA" },
      { days = 180, storage_class = "GLACIER_IR" },
    ]
  }]
}

module "curated" {
  source        = "./modules/s3_bucket"
  name          = "${local.bucket_prefix}-curated"
  force_destroy = var.env == "dev"
  lifecycle_rules = [{
    id              = "rejeitados-expiram"
    prefix          = "rejected/"
    transitions     = []
    expiration_days = 90
  }]
}

module "athena_results" {
  source        = "./modules/s3_bucket"
  name          = "${local.bucket_prefix}-athena-results"
  force_destroy = true
  lifecycle_rules = [{
    id              = "resultados-expiram"
    prefix          = ""
    transitions     = []
    expiration_days = 7
  }]
}

module "artifacts" {
  source        = "./modules/s3_bucket"
  name          = "${local.bucket_prefix}-artifacts"
  force_destroy = true
}
