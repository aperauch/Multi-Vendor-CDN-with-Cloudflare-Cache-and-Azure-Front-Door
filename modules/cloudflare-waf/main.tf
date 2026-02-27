################################################################################
# Cloudflare Zone Security Settings
################################################################################

resource "cloudflare_zone_setting" "security_level" {
  for_each = var.zone_ids

  zone_id    = each.value
  setting_id = "security_level"
  value      = "medium"
}

################################################################################
# Cloudflare Managed Rulesets (WAF)
# Deploys Cloudflare Managed Ruleset and OWASP Core Ruleset
################################################################################

locals {
  # Flatten rulesets for iteration
  managed_ruleset_rules = flatten([
    for config_key, config in var.managed_rulesets : [
      for idx, ruleset in config.rulesets : {
        key      = "${config_key}-${idx}"
        zone_key = config.zone_key
        ruleset  = ruleset
      }
    ]
  ])
}

resource "cloudflare_ruleset" "managed_waf" {
  for_each = { for k, v in var.managed_rulesets : k => v }

  zone_id     = var.zone_ids[each.value.zone_key]
  name        = "Managed WAF Rulesets"
  description = "Deploy Cloudflare Managed and OWASP rulesets"
  kind        = "zone"
  phase       = "http_request_firewall_managed"

  rules = [
    {
      action      = "execute"
      expression  = "true"
      description = "Cloudflare Managed Ruleset"
      enabled     = each.value.rulesets[0].enabled
      action_parameters = {
        id = each.value.rulesets[0].id
      }
    },
    {
      action      = "execute"
      expression  = "true"
      description = "OWASP Core Ruleset"
      enabled     = each.value.rulesets[1].enabled
      action_parameters = {
        id = each.value.rulesets[1].id
      }
    }
  ]
}

################################################################################
# Custom WAF Rules
# Zone-level custom firewall rules
################################################################################

resource "cloudflare_ruleset" "custom_waf" {
  for_each = {
    for zone_key in distinct([for k, v in var.custom_rules : v.zone_key]) : zone_key => {
      zone_key = zone_key
      rules = [for k, v in var.custom_rules : merge(v, { key = k }) if v.zone_key == zone_key]
    }
  }

  zone_id     = var.zone_ids[each.value.zone_key]
  name        = "Custom WAF Rules"
  description = "Custom firewall rules managed by Terraform"
  kind        = "zone"
  phase       = "http_request_firewall_custom"

  rules = [
    for rule in each.value.rules : {
      action      = rule.action
      expression  = rule.expression
      description = rule.description
      enabled     = rule.enabled
    }
  ]
}

################################################################################
# Rate Limiting Rules
# Advanced rate limiting with counting expressions
################################################################################

resource "cloudflare_ruleset" "rate_limiting" {
  for_each = {
    for zone_key in distinct([for k, v in var.rate_limiting_rules : v.zone_key]) : zone_key => {
      zone_key = zone_key
      rules = [for k, v in var.rate_limiting_rules : merge(v, { key = k }) if v.zone_key == zone_key]
    }
  }

  zone_id     = var.zone_ids[each.value.zone_key]
  name        = "Rate Limiting Rules"
  description = "Advanced rate limiting rules managed by Terraform"
  kind        = "zone"
  phase       = "http_ratelimit"

  rules = [
    for rule in each.value.rules : {
      action      = rule.action
      expression  = rule.expression
      description = rule.description
      enabled     = rule.enabled
      ratelimit = {
        characteristics     = rule.characteristics
        period              = rule.period
        requests_per_period = rule.requests_per_period
        mitigation_timeout  = rule.mitigation_timeout
      }
    }
  ]
}

