variable "name" {
  description = "Nome globalmente único do bucket."
  type        = string
}

variable "tags" {
  description = "Tags aplicadas ao bucket."
  type        = map(string)
  default     = {}
}

variable "versioning" {
  description = "Liga o versionamento (recomendado para a camada raw)."
  type        = bool
  default     = false
}

variable "force_destroy" {
  description = "Permite apagar o bucket com objetos dentro (útil só em dev)."
  type        = bool
  default     = false
}

variable "lifecycle_rules" {
  description = "Regras de ciclo de vida por prefixo."
  type = list(object({
    id              = string
    prefix          = string
    transitions     = list(object({ days = number, storage_class = string }))
    expiration_days = optional(number)
  }))
  default = []
}
