################################################################################
# Cloudflare Zone Cache Settings
################################################################################

resource "cloudflare_zone_setting" "browser_cache_ttl" {
  for_each = var.zone_ids

  zone_id    = each.value
  setting_id = "browser_cache_ttl"
  value      = 14400
}

resource "cloudflare_zone_setting" "cache_level" {
  for_each = var.zone_ids

  zone_id    = each.value
  setting_id = "cache_level"
  value      = "aggressive"
}

resource "cloudflare_zone_setting" "always_use_https" {
  for_each = var.zone_ids

  zone_id    = each.value
  setting_id = "always_use_https"
  value      = "on"
}

resource "cloudflare_zone_setting" "min_tls_version" {
  for_each = var.zone_ids

  zone_id    = each.value
  setting_id = "min_tls_version"
  value      = "1.2"
}

resource "cloudflare_zone_setting" "automatic_https_rewrites" {
  for_each = var.zone_ids

  zone_id    = each.value
  setting_id = "automatic_https_rewrites"
  value      = "on"
}

################################################################################
# Cache Rules
# Modern cache rules using Rulesets API
################################################################################

resource "cloudflare_ruleset" "cache_rules" {
  for_each = {
    for zone_key in distinct([for k, v in var.cache_rules : v.zone_key]) : zone_key => {
      zone_key = zone_key
      rules = [for k, v in var.cache_rules : merge(v, { key = k }) if v.zone_key == zone_key]
    }
  }

  zone_id     = var.zone_ids[each.value.zone_key]
  name        = "Cache Rules"
  description = "Cache rules managed by Terraform"
  kind        = "zone"
  phase       = "http_request_cache_settings"

  rules = [
    for rule in each.value.rules : {
      action      = "set_cache_settings"
      expression  = rule.expression
      description = rule.description
      enabled     = true
      action_parameters = {
        cache = rule.action.bypass_cache != true
        edge_ttl = rule.action.edge_ttl != null ? {
          mode    = rule.action.edge_ttl.mode
          default = rule.action.edge_ttl.default
        } : null
        browser_ttl = rule.action.browser_ttl != null ? {
          mode    = rule.action.browser_ttl.mode
          default = rule.action.browser_ttl.default
        } : null
      }
    }
  ]
}

################################################################################
# Redirect Rules
# HTTP to HTTPS and other redirect rules
################################################################################

resource "cloudflare_ruleset" "redirect_rules" {
  for_each = {
    for zone_key in distinct([for k, v in var.redirect_rules : v.zone_key]) : zone_key => {
      zone_key = zone_key
      rules = [for k, v in var.redirect_rules : merge(v, { key = k }) if v.zone_key == zone_key]
    }
  }

  zone_id     = var.zone_ids[each.value.zone_key]
  name        = "Redirect Rules"
  description = "Redirect rules managed by Terraform"
  kind        = "zone"
  phase       = "http_request_dynamic_redirect"

  rules = [
    for rule in each.value.rules : {
      action      = "redirect"
      expression  = rule.expression
      description = rule.description
      enabled     = true
      action_parameters = {
        from_value = {
          status_code           = rule.status_code
          preserve_query_string = rule.preserve_query_string
          target_url = rule.target_url_type == "dynamic" ? {
            expression = rule.target_url
          } : {
            value = rule.target_url
          }
        }
      }
    }
  ]
}
