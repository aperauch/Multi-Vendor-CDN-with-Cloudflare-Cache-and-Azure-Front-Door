output "zone_ids" {
  description = "Map of zone keys to Azure DNS zone IDs"
  value       = { for k, v in azurerm_dns_zone.zones : k => v.id }
}

output "zone_nameservers" {
  description = "Map of zone keys to Azure DNS nameservers"
  value       = { for k, v in azurerm_dns_zone.zones : k => v.name_servers }
}

output "zones" {
  description = "Full zone objects for reference"
  value       = azurerm_dns_zone.zones
}
