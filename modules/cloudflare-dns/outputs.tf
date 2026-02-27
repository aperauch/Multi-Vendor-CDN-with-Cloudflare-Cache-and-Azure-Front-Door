output "zone_ids" {
  description = "Map of zone keys to Cloudflare zone IDs"
  value       = { for k, v in cloudflare_zone.zones : k => v.id }
}

output "zone_nameservers" {
  description = "Map of zone keys to Cloudflare nameservers"
  value       = { for k, v in cloudflare_zone.zones : k => v.name_servers }
}

output "dns_record_ids" {
  description = "Map of record keys to Cloudflare DNS record IDs"
  value = merge(
    { for k, v in cloudflare_dns_record.records : k => v.id },
    { for k, v in cloudflare_dns_record.records_with_data : k => v.id }
  )
}

output "zones" {
  description = "Full zone objects for reference"
  value       = cloudflare_zone.zones
}
