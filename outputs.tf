################################################################################
# Resource Group Outputs
################################################################################

output "resource_group_name" {
  description = "Name of the Azure resource group"
  value       = azurerm_resource_group.main.name
}

output "resource_group_id" {
  description = "ID of the Azure resource group"
  value       = azurerm_resource_group.main.id
}

################################################################################
# Cloudflare DNS Outputs
################################################################################

output "cloudflare_zone_ids" {
  description = "Map of zone names to Cloudflare zone IDs"
  value       = module.cloudflare_dns.zone_ids
}

output "cloudflare_zone_nameservers" {
  description = "Map of zone names to Cloudflare nameservers"
  value       = module.cloudflare_dns.zone_nameservers
}

output "cloudflare_dns_record_ids" {
  description = "Map of DNS record keys to Cloudflare record IDs"
  value       = module.cloudflare_dns.dns_record_ids
}

################################################################################
# Azure DNS Outputs
################################################################################

output "azure_dns_zone_ids" {
  description = "Map of zone names to Azure DNS zone IDs"
  value       = module.azure_dns.zone_ids
}

output "azure_dns_zone_nameservers" {
  description = "Map of zone names to Azure DNS nameservers"
  value       = module.azure_dns.zone_nameservers
}

################################################################################
# Traffic Manager Outputs
################################################################################

output "traffic_manager_profile_ids" {
  description = "Map of profile names to Traffic Manager profile IDs"
  value       = var.traffic_manager_enabled ? module.traffic_manager[0].profile_ids : {}
}

output "traffic_manager_fqdns" {
  description = "Map of profile names to Traffic Manager FQDNs"
  value       = var.traffic_manager_enabled ? module.traffic_manager[0].profile_fqdns : {}
}

################################################################################
# Azure Front Door Outputs
################################################################################

output "front_door_profile_ids" {
  description = "Map of profile names to Azure Front Door profile IDs"
  value       = var.front_door_enabled ? module.front_door[0].profile_ids : {}
}

output "front_door_endpoint_hostnames" {
  description = "Map of endpoint names to Azure Front Door hostnames"
  value       = var.front_door_enabled ? module.front_door[0].endpoint_hostnames : {}
}

################################################################################
# Cloudflare Advanced Certificates
################################################################################

output "cloudflare_certificate_packs" {
  description = "Cloudflare Advanced Certificate Pack details"
  value = var.enable_advanced_certificates ? {
    for key, cert in cloudflare_certificate_pack.advanced_certs : key => {
      id     = cert.id
      hosts  = cert.hosts
      status = cert.status
      ca     = cert.certificate_authority
    }
  } : {}
}

################################################################################
# Combined DNS Configuration Summary
################################################################################

output "dns_configuration_summary" {
  description = "Summary of DNS configuration for both providers"
  value = {
    cloudflare = {
      nameservers = module.cloudflare_dns.zone_nameservers
      zone_ids    = module.cloudflare_dns.zone_ids
    }
    azure = {
      nameservers = module.azure_dns.zone_nameservers
      zone_ids    = module.azure_dns.zone_ids
    }
    traffic_manager_fqdns = var.traffic_manager_enabled ? module.traffic_manager[0].profile_fqdns : {}
    front_door_hostnames  = var.front_door_enabled ? module.front_door[0].endpoint_hostnames : {}
  }
}
