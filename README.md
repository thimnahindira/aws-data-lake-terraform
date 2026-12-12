# Data lake serverless na AWS com Terraform

> **Projeto de estudos.** Reconstruo aqui, em escala pequena e com dados públicos, a
> arquitetura de dados em nuvem que pratico no trabalho (S3, Glue, Athena e Terraform),
> e uso o projeto para estudar peças que quero dominar melhor: orquestração com Step
> Functions, partition projection, menor privilégio no IAM e controle de custo.

Todo dia o pipeline busca a previsão do tempo hora a hora de 10 capitais brasileiras na
API pública do [Open-Meteo](https://open-meteo.com/), guarda o dado bruto, transforma em
Parquet particionado e confere a qualidade antes de dar o dia como concluído. Toda a
infraestrutura é código: `terraform apply` sobe tudo, `terraform destroy` apaga tudo.

## Arquitetura

```mermaid
flowchart LR
    SCH[EventBridge Scheduler<br/>06:00 BRT] --> SFN
    subgraph SFN[Step Functions]
      direction LR
      I[Lambda<br/>ingestão] --> G[Glue job<br/>PySpark] --> Q[Athena<br/>checagem de qualidade] --> OK{linhas >= mínimo?}
    end
    API[(API Open-Meteo)] --> I
    I -->|JSON bruto| RAW[(S3 raw<br/>versionado)]
    RAW --> G
    G -->|Parquet dt/city| CUR[(S3 curated)]
    G -->|leituras impossíveis| REJ[(S3 curated/rejected)]
    CUR --- CAT[Glue Data Catalog<br/>partition projection]
    CAT --> ATH[Athena workgroup<br/>limite de custo]
    OK -- não --> SNS[SNS e-mail]
    SFN -. falha .-> CW[CloudWatch alarm] --> SNS
    BUD[AWS Budgets] --> SNS
```

## O que o projeto mostra

| Tema | Onde está |
|---|---|
| Infraestrutura como código com módulo reutilizável de bucket seguro | [`infra/modules/s3_bucket`](infra/modules/s3_bucket) |
| Camadas raw e curated, ciclo de vida para classes de armazenamento frias | [`infra/storage.tf`](infra/storage.tf) |
| Ingestão idempotente com nova tentativa e validação do formato da fonte | [`src/ingestion/handler.py`](src/ingestion/handler.py) |
| Transformação PySpark no Glue com separação de leituras inválidas | [`src/glue/curate_weather.py`](src/glue/curate_weather.py) |
| Catálogo com partition projection (sem crawler, sem MSCK REPAIR) | [`infra/processing.tf`](infra/processing.tf) |
| Orquestração com checagem de qualidade e alerta | [`infra/states/pipeline.asl.json`](infra/states/pipeline.asl.json) |
| Um papel IAM por componente, com o mínimo de permissão | [`infra/iam.tf`](infra/iam.tf) |
| Observabilidade e custo: alarmes, orçamento, limite por consulta no Athena | [`infra/monitoring.tf`](infra/monitoring.tf), [`infra/analytics.tf`](infra/analytics.tf) |
| Ambientes dev e prod, estado remoto com trava nativa do S3 | [`infra/envs/`](infra/envs), [`bootstrap/`](bootstrap) |
| CI: testes, `terraform validate` e varredura de segurança (Checkov) | [`.github/workflows/ci.yml`](.github/workflows/ci.yml) |

## Decisões de arquitetura

| Decisão | Por quê |
|---|---|
| **Serverless de ponta a ponta** | Não há servidor ligado esperando: paga-se por execução. Para um volume diário pequeno, é a opção mais barata e com menos operação. |
| **Raw guarda a resposta da API sem mexer** | Se a transformação tiver bug, dá para reprocessar a partir do bruto. O versionamento protege contra sobrescrita acidental. |
| **Parquet particionado por `dt` e `city`** | O Athena cobra por byte lido. Com partição e formato colunar, uma consulta de um dia numa cidade lê uma fração mínima dos dados. |
| **Partition projection em vez de crawler** | As partições são previsíveis (data e lista de cidades). Projetar é de graça, instantâneo e não depende de rodar crawler. |
| **Qualidade como etapa do pipeline** | O dia só é "sucesso" se a curated tiver as linhas esperadas. Falha vira e-mail, não descoberta no dashboard. |
| **Sobrescrita dinâmica de partição** | Reprocessar um dia troca só aquele dia. O pipeline pode rodar de novo sem duplicar dados. |
| **Limite de bytes por consulta e orçamento** | Proteção contra a consulta sem filtro que lê o lake inteiro e contra surpresa na fatura. |

## Quanto custa

Estimativa para rodar uma vez por dia em `sa-east-1` (confira os preços atuais da AWS):

| Serviço | Uso mensal | Ordem de grandeza |
|---|---|---|
| Glue (2 workers G.1X, ~2 min/dia) | ~60 execuções | menos de US$ 2 |
| Lambda, Step Functions, Scheduler | ~30 execuções | dentro do nível gratuito |
| S3 e Athena | poucos MB | centavos |

O orçamento configurado avisa por e-mail em 80% e 100% do limite. Em dev, o agendamento
nasce desligado: você dispara quando quiser e roda `terraform destroy` no fim.

## Como rodar

Passo a passo completo em [`docs/como-rodar.md`](docs/como-rodar.md). Em resumo:

```bash
# 1. uma vez: bucket do estado do Terraform
cd bootstrap && terraform init && terraform apply

# 2. ambiente dev
cd ../infra
terraform init -backend-config=envs/dev.backend.hcl
terraform apply -var-file=envs/dev.tfvars -var="alert_email=voce@exemplo.com"

# 3. disparar o pipeline para uma data
aws stepfunctions start-execution \
  --state-machine-arn "$(terraform output -raw state_machine_arn)" \
  --input '{"dt":"2026-12-01"}'
```

**Testes locais** (Python 3.12 e Java 17): `pip install -e ".[dev]" && pytest -q`

## Estrutura

```
bootstrap/          bucket do estado remoto (roda uma vez)
infra/              Terraform: um arquivo por componente
infra/modules/      módulo de bucket S3 seguro
infra/states/       definição da máquina de estados (ASL)
infra/envs/         variáveis e backend de dev e prod
src/ingestion/      Lambda de ingestão
src/glue/           script PySpark do Glue
sql/                consultas salvas no Athena
tests/              testes da Lambda e da transformação
```

## Próximos passos de estudo

- [ ] Lake Formation para permissões por coluna
- [ ] Apache Iceberg na curated, com `MERGE` e time travel no Athena
- [ ] Deploy pelo GitHub Actions com OIDC (sem chave de acesso guardada)
- [ ] Painel no QuickSight sobre a view `clima_diario`

## Diário de estudo

<!-- Anote aqui o que aprendeu ao subir: erros de permissão, tempo do Glue, custo real
     do mês. Isso vira ótima conversa em entrevista. -->
