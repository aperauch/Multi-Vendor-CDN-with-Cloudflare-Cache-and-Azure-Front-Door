################################################################################
# Cloudflare Origin Rules - Host Header Mapping for Multi-CDN Architecture
# Rewrites DNS resolution and Host header for traffic routed via ATM/CF LB.
# This replaces SSL for SaaS Custom Hostnames -- no paid add-on required.
#
# How it works:
# 1. Traffic arrives at Cloudflare on the proxied entry point (e.g., cf-www)
#    with Host header set to the public hostname (e.g., www.example.com)
# 2. The Origin Rule matches on the public hostname and rewrites the DNS
#    resolution to the proxied entry point, correcting the origin routing
# 3. The Host header override also updates the SNI value automatically
################################################################################

resource "cloudflare_ruleset" "origin_rules" {
  for_each = {
    for zone_key in distinct([for k, v in var.origin_rules : v.zone_key]) : zone_key => {
      zone_key = zone_key
      rules = [for k, v in var.origin_rules : merge(v, { key = k }) if v.zone_key == zone_key]
    }
  }

  zone_id = var.zone_ids[each.value.zone_key]
  name    = "Origin Rules"
  kind    = "zone"
  phase   = "http_request_origin"

  rules = [
    for rule in each.value.rules : {
      action = "route"
      action_parameters = {
        host_header = rule.origin_hostname
        origin = {
          host = rule.origin_hostname
        }
      }
      expression  = "(http.host eq \"${rule.public_hostname}\")"
      description = rule.description != null ? rule.description : "Rewrite ${rule.public_hostname} to ${rule.origin_hostname} for ATM/CF LB routed traffic"
      enabled     = rule.enabled
    }
  ]
}
