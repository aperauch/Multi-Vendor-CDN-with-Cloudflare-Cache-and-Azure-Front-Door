################################################################################
# Azure DNS Zones
################################################################################

resource "azurerm_dns_zone" "zones" {
  for_each = { for k, v in var.zones : k => v if v.azure_dns_enabled }

  name                = each.value.domain
  resource_group_name = var.resource_group_name

  tags = var.tags
}

################################################################################
# Azure DNS Records - A Records
################################################################################

resource "azurerm_dns_a_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.type == "A" && v.content != null }

  name                = each.value.name == "@" ? "@" : each.value.name
  zone_name           = azurerm_dns_zone.zones[each.value.zone_key].name
  resource_group_name = var.resource_group_name
  ttl                 = each.value.ttl
  records             = [each.value.content]

  tags = var.tags
}

################################################################################
# Azure DNS Records - AAAA Records
################################################################################

resource "azurerm_dns_aaaa_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.type == "AAAA" && v.content != null }

  name                = each.value.name == "@" ? "@" : each.value.name
  zone_name           = azurerm_dns_zone.zones[each.value.zone_key].name
  resource_group_name = var.resource_group_name
  ttl                 = each.value.ttl
  records             = [each.value.content]

  tags = var.tags
}

################################################################################
# Azure DNS Records - CNAME Records
################################################################################

resource "azurerm_dns_cname_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.type == "CNAME" }

  name                = each.value.name
  zone_name           = azurerm_dns_zone.zones[each.value.zone_key].name
  resource_group_name = var.resource_group_name
  ttl                 = each.value.ttl
  record              = each.value.content

  tags = var.tags
}

################################################################################
# Azure DNS Records - MX Records
################################################################################

resource "azurerm_dns_mx_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.type == "MX" }

  name                = each.value.name == "@" ? "@" : each.value.name
  zone_name           = azurerm_dns_zone.zones[each.value.zone_key].name
  resource_group_name = var.resource_group_name
  ttl                 = each.value.ttl

  record {
    preference = each.value.priority != null ? each.value.priority : 10
    exchange   = each.value.content
  }

  tags = var.tags
}

################################################################################
# Azure DNS Records - TXT Records
################################################################################

resource "azurerm_dns_txt_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.type == "TXT" }

  name                = each.value.name == "@" ? "@" : each.value.name
  zone_name           = azurerm_dns_zone.zones[each.value.zone_key].name
  resource_group_name = var.resource_group_name
  ttl                 = each.value.ttl

  record {
    value = each.value.content
  }

  tags = var.tags
}

################################################################################
# Azure DNS Records - NS Records (for subdomain delegation)
################################################################################

resource "azurerm_dns_ns_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.type == "NS" && v.name != "@" }

  name                = each.value.name
  zone_name           = azurerm_dns_zone.zones[each.value.zone_key].name
  resource_group_name = var.resource_group_name
  ttl                 = each.value.ttl
  records             = [each.value.content]

  tags = var.tags
}

################################################################################
# Azure DNS Records - CAA Records
################################################################################

resource "azurerm_dns_caa_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.type == "CAA" && v.data != null }

  name                = each.value.name == "@" ? "@" : each.value.name
  zone_name           = azurerm_dns_zone.zones[each.value.zone_key].name
  resource_group_name = var.resource_group_name
  ttl                 = each.value.ttl

  record {
    flags = coalesce(each.value.data.flags, "0")
    tag   = each.value.data.tag
    value = each.value.data.value
  }

  tags = var.tags
}

################################################################################
# Azure DNS Records - SRV Records
################################################################################

resource "azurerm_dns_srv_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.type == "SRV" && v.data != null }

  name                = each.value.name
  zone_name           = azurerm_dns_zone.zones[each.value.zone_key].name
  resource_group_name = var.resource_group_name
  ttl                 = each.value.ttl

  record {
    priority = each.value.data.priority
    weight   = each.value.data.weight
    port     = each.value.data.port
    target   = each.value.data.target
  }

  tags = var.tags
}
