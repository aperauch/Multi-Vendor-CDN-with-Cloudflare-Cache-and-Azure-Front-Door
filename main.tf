################################################################################
# Local Values
################################################################################

locals {
  common_tags = merge(
    {
      Project     = var.project_name
      Environment = var.environment
      ManagedBy   = "terraform"
    },
    var.tags
  )

  resource_prefix = "${var.project_name}-${var.environment}"
}

################################################################################
# Resource Group for Azure Resources
################################################################################

resource "azurerm_resource_group" "main" {
  name     = "${local.resource_prefix}-rg"
  location = var.azure_location
  tags     = local.common_tags
}

################################################################################
# Cloudflare DNS Module
################################################################################

module "cloudflare_dns" {
  source = "./modules/cloudflare-dns"

  account_id  = var.cloudflare_account_id
  zones       = var.zones
  dns_records = var.dns_records
}

################################################################################
# Azure DNS Module
################################################################################

module "azure_dns" {
  source = "./modules/azure-dns"

  resource_group_name = azurerm_resource_group.main.name
  location            = azurerm_resource_group.main.location
  zones               = var.zones
  dns_records         = length(var.azure_dns_records) > 0 ? var.azure_dns_records : var.dns_records
  cloudflare_zone_ids = module.cloudflare_dns.zone_ids
  tags                = local.common_tags
}

################################################################################
# Azure Traffic Manager Module
################################################################################

module "traffic_manager" {
  source = "./modules/azure-traffic-manager"
  count  = var.traffic_manager_enabled ? 1 : 0

  resource_group_name = azurerm_resource_group.main.name
  resource_prefix     = local.resource_prefix
  profiles            = var.traffic_manager_profiles
  endpoints           = var.traffic_manager_endpoints
  tags                = local.common_tags
}

################################################################################
# Azure Front Door Module
################################################################################

module "front_door" {
  source = "./modules/azure-front-door"
  count  = var.front_door_enabled ? 1 : 0

  resource_group_name = azurerm_resource_group.main.name
  resource_prefix     = local.resource_prefix
  profiles            = var.front_door_profiles
  endpoints           = var.front_door_endpoints
  origin_groups       = var.front_door_origin_groups
  origins             = var.front_door_origins
  routes              = var.front_door_routes
  custom_domains      = var.front_door_custom_domains
  tags                = local.common_tags
}

################################################################################
# Cloudflare WAF Module
################################################################################

module "cloudflare_waf" {
  source = "./modules/cloudflare-waf"
  count  = var.enable_cloudflare_waf ? 1 : 0

  zone_ids            = module.cloudflare_dns.zone_ids
  custom_rules        = var.waf_custom_rules
  managed_rulesets    = var.waf_managed_rulesets
  rate_limiting_rules = var.rate_limiting_rules
}

################################################################################
# Cloudflare Rules Module (Cache, Redirects, Page Rules)
################################################################################

module "cloudflare_rules" {
  source = "./modules/cloudflare-rules"
  count  = var.enable_cloudflare_rules ? 1 : 0

  zone_ids       = module.cloudflare_dns.zone_ids
  cache_rules    = var.cache_rules
  redirect_rules = var.redirect_rules
  page_rules     = var.page_rules
}

################################################################################
# Split Delegation: Azure NS Records in Cloudflare
# Adds Azure DNS nameservers to Cloudflare zones for split delegation
################################################################################

resource "cloudflare_dns_record" "azure_ns_records" {
  for_each = var.enable_split_delegation ? {
    for pair in flatten([
      for zone_key, zone in var.zones : [
        for idx, ns in module.azure_dns.zone_nameservers[zone_key] : {
          key      = "${zone_key}-azure-ns-${idx}"
          zone_id  = module.cloudflare_dns.zone_ids[zone_key]
          name     = "@"
          ns       = ns
        }
      ]
    ]) : pair.key => pair
  } : {}

  zone_id = each.value.zone_id
  name    = each.value.name
  type    = "NS"
  content = each.value.ns
  ttl     = 300
}

################################################################################
# Split Delegation: Cloudflare NS Records in Azure DNS
# NOTE: Azure DNS does not allow modifying apex (@) NS records - they are
# auto-created and locked. Split delegation must be configured at the
# REGISTRAR level by adding both Cloudflare and Azure NS records there.
# The azure_ns_records resource above adds Azure NS to Cloudflare zones.
################################################################################

################################################################################
# Cloudflare Advanced Certificates
# Wildcard certificates with Google Trust Services CA, 90-day validity
################################################################################

resource "cloudflare_certificate_pack" "advanced_certs" {
  for_each = var.enable_advanced_certificates ? var.zones : {}

  zone_id               = module.cloudflare_dns.zone_ids[each.key]
  type                  = "advanced"
  certificate_authority = "google"
  validation_method     = "txt"
  validity_days         = 90
  cloudflare_branding   = false

  hosts = [
    each.value.domain,
    "*.${each.value.domain}"
  ]
}

################################################################################
# Cloudflare SSL/TLS Settings
# Configure SSL mode for each zone
################################################################################

resource "cloudflare_zone_setting" "ssl_mode" {
  for_each = var.zones

  zone_id    = module.cloudflare_dns.zone_ids[each.key]
  setting_id = "ssl"
  value      = "full"  # Cloudflare connects to origin via HTTPS
}

################################################################################
# Cloudflare Origin Rules - Host Header Mapping for Multi-CDN Architecture
# Rewrites DNS resolution and Host header for traffic routed via ATM/CF LB.
# This replaces SSL for SaaS Custom Hostnames — no paid add-on required.
#
# How it works:
# 1. Traffic arrives at Cloudflare on the proxied entry point (e.g., cf-www)
#    with Host header set to the public hostname (e.g., www.example.com)
# 2. The Origin Rule matches on the public hostname and rewrites the DNS
#    resolution to the proxied entry point, correcting the origin routing
# 3. The Host header override also updates the SNI value automatically
################################################################################

resource "cloudflare_ruleset" "origin_rules" {
  for_each = var.enable_origin_rules ? {
    for zone_key in distinct([for k, v in var.origin_rules : v.zone_key]) : zone_key => {
      zone_key = zone_key
      rules = [for k, v in var.origin_rules : merge(v, { key = k }) if v.zone_key == zone_key]
    }
  } : {}

  zone_id = module.cloudflare_dns.zone_ids[each.value.zone_key]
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

  depends_on = [module.cloudflare_dns]
}
