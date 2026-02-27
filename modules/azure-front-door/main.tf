################################################################################
# Azure Front Door Profiles
################################################################################

resource "azurerm_cdn_frontdoor_profile" "profiles" {
  for_each = var.profiles

  name                     = "${var.resource_prefix}-${each.key}-afd"
  resource_group_name      = var.resource_group_name
  sku_name                 = each.value.sku_name
  response_timeout_seconds = each.value.response_timeout_seconds

  tags = var.tags
}

################################################################################
# Azure Front Door Endpoints
################################################################################

resource "azurerm_cdn_frontdoor_endpoint" "endpoints" {
  for_each = var.endpoints

  name                     = "${var.resource_prefix}-${each.key}"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.profiles[each.value.profile_key].id
  enabled                  = each.value.enabled

  tags = var.tags
}

################################################################################
# Azure Front Door Origin Groups
################################################################################

resource "azurerm_cdn_frontdoor_origin_group" "origin_groups" {
  for_each = var.origin_groups

  name                     = each.key
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.profiles[each.value.profile_key].id
  session_affinity_enabled = each.value.session_affinity_enabled

  restore_traffic_time_to_healed_or_new_endpoint_in_minutes = each.value.restore_traffic_time_to_healed_or_new_endpoint

  health_probe {
    interval_in_seconds = each.value.health_probe_interval_in_seconds
    path                = each.value.health_probe_path
    protocol            = each.value.health_probe_protocol
    request_type        = each.value.health_probe_request_type
  }

  load_balancing {
    additional_latency_in_milliseconds = each.value.load_balancing_additional_latency_in_milliseconds
    sample_size                        = each.value.load_balancing_sample_size
    successful_samples_required        = each.value.load_balancing_successful_samples_required
  }
}

################################################################################
# Azure Front Door Origins
################################################################################

resource "azurerm_cdn_frontdoor_origin" "origins" {
  for_each = var.origins

  name                          = each.key
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.origin_groups[each.value.origin_group_key].id
  enabled                       = each.value.enabled

  certificate_name_check_enabled = each.value.certificate_name_check_enabled
  host_name                      = each.value.host_name
  http_port                      = each.value.http_port
  https_port                     = each.value.https_port
  origin_host_header             = each.value.origin_host_header != null ? each.value.origin_host_header : each.value.host_name
  priority                       = each.value.priority
  weight                         = each.value.weight
}

################################################################################
# Azure Front Door Routes
################################################################################

resource "azurerm_cdn_frontdoor_route" "routes" {
  for_each = var.routes

  name                          = each.key
  cdn_frontdoor_endpoint_id     = azurerm_cdn_frontdoor_endpoint.endpoints[each.value.endpoint_key].id
  cdn_frontdoor_origin_group_id = azurerm_cdn_frontdoor_origin_group.origin_groups[each.value.origin_group_key].id
  cdn_frontdoor_origin_ids      = [for k in each.value.origin_keys : azurerm_cdn_frontdoor_origin.origins[k].id]
  cdn_frontdoor_custom_domain_ids = length(each.value.custom_domain_keys) > 0 ? [
    for k in each.value.custom_domain_keys : azurerm_cdn_frontdoor_custom_domain.custom_domains[k].id
  ] : null

  patterns_to_match      = each.value.patterns_to_match
  supported_protocols    = each.value.supported_protocols
  forwarding_protocol    = each.value.forwarding_protocol
  https_redirect_enabled = each.value.https_redirect_enabled
  link_to_default_domain = each.value.link_to_default_domain

  dynamic "cache" {
    for_each = each.value.cache_enabled ? [1] : []
    content {
      query_string_caching_behavior = each.value.cache_query_string_caching_behavior
      compression_enabled           = each.value.cache_compression_enabled
      content_types_to_compress     = each.value.cache_content_types_to_compress
    }
  }
}

################################################################################
# Azure Front Door Custom Domains
################################################################################

resource "azurerm_cdn_frontdoor_custom_domain" "custom_domains" {
  for_each = var.custom_domains

  name                     = replace(each.key, ".", "-")
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.profiles[each.value.profile_key].id
  host_name                = each.value.host_name

  tls {
    certificate_type = each.value.tls.certificate_type
  }
}

################################################################################
# Azure Front Door WAF Policy
################################################################################

resource "azurerm_cdn_frontdoor_firewall_policy" "waf" {
  for_each = { for k, v in var.profiles : k => v if v.sku_name == "Premium_AzureFrontDoor" }

  name                              = replace("${var.resource_prefix}-${each.key}-waf", "-", "")
  resource_group_name               = var.resource_group_name
  sku_name                          = each.value.sku_name
  enabled                           = true
  mode                              = "Prevention"
  redirect_url                      = null
  custom_block_response_status_code = 403

  managed_rule {
    type    = "Microsoft_DefaultRuleSet"
    version = "2.1"
    action  = "Block"
  }

  managed_rule {
    type    = "Microsoft_BotManagerRuleSet"
    version = "1.0"
    action  = "Block"
  }

  tags = var.tags
}

################################################################################
# Azure Front Door Security Policy (links WAF to endpoints)
################################################################################

resource "azurerm_cdn_frontdoor_security_policy" "security" {
  for_each = { for k, v in var.profiles : k => v if v.sku_name == "Premium_AzureFrontDoor" }

  name                     = "${each.key}-security-policy"
  cdn_frontdoor_profile_id = azurerm_cdn_frontdoor_profile.profiles[each.key].id

  security_policies {
    firewall {
      cdn_frontdoor_firewall_policy_id = azurerm_cdn_frontdoor_firewall_policy.waf[each.key].id

      association {
        patterns_to_match = ["/*"]

        dynamic "domain" {
          for_each = { for ek, ev in var.endpoints : ek => ev if ev.profile_key == each.key }
          content {
            cdn_frontdoor_domain_id = azurerm_cdn_frontdoor_endpoint.endpoints[domain.key].id
          }
        }
      }
    }
  }
}
