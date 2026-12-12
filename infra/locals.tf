data "aws_caller_identity" "current" {}

locals {
  name       = "${var.project}-${var.env}"
  account_id = data.aws_caller_identity.current.account_id
  # Sufixo com o ID da conta garante nome de bucket único no mundo.
  bucket_prefix = "${local.name}-${local.account_id}"

  tags = {
    project     = var.project
    environment = var.env
    managed_by  = "terraform"
    cost_center = "estudos-dados"
  }

  cities = [
    "sao_paulo", "rio_de_janeiro", "belo_horizonte", "curitiba", "porto_alegre",
    "salvador", "recife", "fortaleza", "manaus", "brasilia",
  ]
}
