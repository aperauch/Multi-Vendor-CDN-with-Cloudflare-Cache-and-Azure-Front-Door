################################################################################
# Azure Traffic Manager Profiles
################################################################################

resource "azurerm_traffic_manager_profile" "profiles" {
  for_each = var.profiles

  name                   = "${var.resource_prefix}-${each.key}-tm"
  resource_group_name    = var.resource_group_name
  traffic_routing_method = each.value.routing_method

  dns_config {
    relative_name = "${var.resource_prefix}-${each.key}"
    ttl           = each.value.dns_ttl
  }

  monitor_config {
    protocol                     = each.value.monitor_protocol
    port                         = each.value.monitor_port
    path                         = each.value.monitor_path
    interval_in_seconds          = each.value.monitor_interval_in_seconds
    timeout_in_seconds           = each.value.monitor_timeout_in_seconds
    tolerated_number_of_failures = each.value.monitor_tolerated_failures
    expected_status_code_ranges  = each.value.expected_status_code_ranges

    dynamic "custom_header" {
      for_each = each.value.custom_headers
      content {
        name  = custom_header.key
        value = custom_header.value
      }
    }
  }

  traffic_view_enabled = each.value.traffic_view_enabled
  max_return           = each.value.routing_method == "MultiValue" ? each.value.max_return : null

  tags = var.tags
}

################################################################################
# Azure Traffic Manager External Endpoints (for Cloudflare and other external targets)
################################################################################

resource "azurerm_traffic_manager_external_endpoint" "external" {
  for_each = { for k, v in var.endpoints : k => v if v.type == "external" }

  name         = each.key
  profile_id   = azurerm_traffic_manager_profile.profiles[each.value.profile_key].id
  target       = each.value.target
  priority     = each.value.priority
  weight       = each.value.weight
  enabled      = each.value.enabled
  endpoint_location = each.value.endpoint_location

  dynamic "custom_header" {
    for_each = each.value.custom_headers
    content {
      name  = custom_header.key
      value = custom_header.value
    }
  }
}

################################################################################
# Azure Traffic Manager Azure Endpoints (for Azure Front Door, etc.)
################################################################################

resource "azurerm_traffic_manager_azure_endpoint" "azure" {
  for_each = { for k, v in var.endpoints : k => v if v.type == "azure" }

  name         = each.key
  profile_id   = azurerm_traffic_manager_profile.profiles[each.value.profile_key].id
  target_resource_id = each.value.target
  priority     = each.value.priority
  weight       = each.value.weight
  enabled      = each.value.enabled

  dynamic "custom_header" {
    for_each = each.value.custom_headers
    content {
      name  = custom_header.key
      value = custom_header.value
    }
  }
}
