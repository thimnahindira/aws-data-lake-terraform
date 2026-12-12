# Troque <ACCOUNT_ID> pelo ID da sua conta (o bucket é criado em bootstrap/).
bucket       = "datalake-clima-tfstate-<ACCOUNT_ID>"
key          = "datalake-clima/prod/terraform.tfstate"
region       = "sa-east-1"
encrypt      = true
use_lockfile = true
