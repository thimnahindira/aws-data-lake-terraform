variable "project" {
  description = "Prefixo de todos os recursos."
  type        = string
  default     = "datalake-clima"
}

variable "env" {
  description = "Ambiente: dev ou prod."
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.env)
    error_message = "env precisa ser dev ou prod."
  }
}

variable "region" {
  description = "Região AWS."
  type        = string
  default     = "sa-east-1"
}

variable "alert_email" {
  description = "E-mail que recebe alertas de falha e de orçamento (confirme a inscrição no SNS)."
  type        = string
}

variable "schedule_expression" {
  description = "Quando o pipeline roda (EventBridge Scheduler, horário de Brasília)."
  type        = string
  default     = "cron(0 6 * * ? *)"
}

variable "schedule_enabled" {
  description = "Liga ou desliga o agendamento diário."
  type        = bool
  default     = true
}

variable "monthly_budget_usd" {
  description = "Orçamento mensal; alerta em 80% e 100%."
  type        = number
  default     = 5
}

variable "athena_bytes_scanned_cutoff" {
  description = "Limite de bytes lidos por consulta no workgroup (proteção de custo)."
  type        = number
  default     = 1073741824 # 1 GB
}

variable "glue_workers" {
  description = "Quantidade de workers G.1X do Glue job."
  type        = number
  default     = 2
}

variable "min_expected_rows" {
  description = "Mínimo de linhas por dia na curated para o pipeline considerar sucesso."
  type        = number
  default     = 200 # 10 cidades x 24 horas = 240
}
