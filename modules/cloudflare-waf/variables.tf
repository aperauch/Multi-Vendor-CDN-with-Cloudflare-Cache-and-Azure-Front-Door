variable "zone_ids" {
  description = "Map of zone keys to Cloudflare zone IDs"
  type        = map(string)
}

variable "custom_rules" {
  description = "Map of custom WAF rules"
  type = map(object({
    zone_key    = string
    description = optional(string)
    expression  = string
    action      = string
    enabled     = optional(bool, true)
  }))
  default = {}
}

variable "managed_rulesets" {
  description = "Cloudflare managed rulesets to enable per zone"
  type = map(object({
    zone_key = string
    rulesets = list(object({
      id      = string
      enabled = optional(bool, true)
      overrides = optional(list(object({
        rules = optional(list(object({
          id      = string
          action  = optional(string)
          enabled = optional(bool)
        })), [])
        categories = optional(list(object({
          category = string
          action   = optional(string)
          enabled  = optional(bool)
        })), [])
      })), [])
    }))
  }))
  default = {}
}

variable "rate_limiting_rules" {
  description = "Map of advanced rate limiting rules"
  type = map(object({
    zone_key            = string
    description         = optional(string)
    expression          = string
    action              = string
    enabled             = optional(bool, true)
    characteristics     = list(string)
    period              = number
    requests_per_period = number
    mitigation_timeout  = number
  }))
  default = {}
}
