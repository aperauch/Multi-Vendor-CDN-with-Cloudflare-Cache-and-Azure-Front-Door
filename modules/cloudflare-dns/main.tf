################################################################################
# Cloudflare Zones
################################################################################

resource "cloudflare_zone" "zones" {
  for_each = { for k, v in var.zones : k => v if v.cloudflare_enabled }

  account = {
    id = var.account_id
  }
  name   = each.value.domain
  paused = each.value.paused
}

################################################################################
# Cloudflare DNS Records
################################################################################

resource "cloudflare_dns_record" "records" {
  for_each = { for k, v in var.dns_records : k => v if v.data == null }

  zone_id  = cloudflare_zone.zones[each.value.zone_key].id
  name     = each.value.name
  type     = each.value.type
  content  = each.value.content
  ttl      = each.value.proxied ? 1 : each.value.ttl
  proxied  = each.value.proxied
  priority = each.value.priority
}

resource "cloudflare_dns_record" "records_with_data" {
  for_each = { for k, v in var.dns_records : k => v if v.data != null }

  zone_id  = cloudflare_zone.zones[each.value.zone_key].id
  name     = each.value.name
  type     = each.value.type
  ttl      = each.value.ttl
  proxied  = each.value.proxied
  priority = each.value.priority
  data     = each.value.data
}
