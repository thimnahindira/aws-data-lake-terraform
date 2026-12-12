# Como rodar

## Pré-requisitos

- Uma conta AWS (o nível gratuito cobre quase tudo; o Glue custa alguns centavos por execução).
- [AWS CLI](https://docs.aws.amazon.com/cli/) configurada (`aws configure` ou `aws sso login`).
- [Terraform](https://developer.hashicorp.com/terraform/install) 1.10 ou mais novo.

## 1. Bucket do estado (uma vez por conta)

```bash
cd bootstrap
terraform init
terraform apply
```

Anote o `state_bucket` da saída e troque `<ACCOUNT_ID>` em `infra/envs/dev.backend.hcl`
e `infra/envs/prod.backend.hcl`.

## 2. Subir o ambiente dev

```bash
cd ../infra
terraform init -backend-config=envs/dev.backend.hcl
terraform plan  -var-file=envs/dev.tfvars -var="alert_email=voce@exemplo.com"
terraform apply -var-file=envs/dev.tfvars -var="alert_email=voce@exemplo.com"
```

Você recebe um e-mail do SNS: **confirme a inscrição** para receber os alertas.

## 3. Rodar o pipeline

```bash
aws stepfunctions start-execution \
  --state-machine-arn "$(terraform output -raw state_machine_arn)" \
  --input '{"dt":"2026-12-01"}'
```

Rode para 3 a 5 datas recentes diferentes para ter histórico. No console do **Step
Functions** dá para ver cada etapa ficando verde (ou onde falhou e por quê).

## 4. Ver os resultados no Athena

1. Abra o **Athena**, escolha o workgroup `datalake-clima-dev`.
2. Em **Saved queries**, rode `01-criar-view-clima-diario` uma vez.
3. Rode as outras consultas salvas: qualidade do dia, cidades mais chuvosas e
   amplitude térmica.

Repare em **Data scanned** embaixo de cada resultado: com partição e Parquet, consultas
de um dia leem poucos KB.

## 5. Provocar uma falha (bom para explicar em entrevista)

Dispare para uma data futura distante, que a API não tem:

```bash
aws stepfunctions start-execution --state-machine-arn "$(terraform output -raw state_machine_arn)" \
  --input '{"dt":"2030-01-01"}'
```

A ingestão falha, a máquina de estados vai para `AvisarFalha` e você recebe o e-mail.

## 6. Apagar tudo

```bash
terraform destroy -var-file=envs/dev.tfvars -var="alert_email=voce@exemplo.com"
```

Em dev os buckets são criados com `force_destroy`, então o destroy apaga os dados também.
