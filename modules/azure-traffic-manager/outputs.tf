output "profile_ids" {
  description = "Map of profile keys to Traffic Manager profile IDs"
  value       = { for k, v in azurerm_traffic_manager_profile.profiles : k => v.id }
}

output "profile_fqdns" {
  description = "Map of profile keys to Traffic Manager FQDNs"
  value       = { for k, v in azurerm_traffic_manager_profile.profiles : k => v.fqdn }
}

output "profiles" {
  description = "Full profile objects for reference"
  value       = azurerm_traffic_manager_profile.profiles
}
