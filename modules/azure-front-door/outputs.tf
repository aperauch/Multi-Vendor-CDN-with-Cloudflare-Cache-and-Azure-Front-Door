output "profile_ids" {
  description = "Map of profile keys to Azure Front Door profile IDs"
  value       = { for k, v in azurerm_cdn_frontdoor_profile.profiles : k => v.id }
}

output "profile_resource_guids" {
  description = "Map of profile keys to Azure Front Door profile resource GUIDs"
  value       = { for k, v in azurerm_cdn_frontdoor_profile.profiles : k => v.resource_guid }
}

output "endpoint_ids" {
  description = "Map of endpoint keys to Azure Front Door endpoint IDs"
  value       = { for k, v in azurerm_cdn_frontdoor_endpoint.endpoints : k => v.id }
}

output "endpoint_hostnames" {
  description = "Map of endpoint keys to Azure Front Door hostnames"
  value       = { for k, v in azurerm_cdn_frontdoor_endpoint.endpoints : k => v.host_name }
}

output "origin_group_ids" {
  description = "Map of origin group keys to Azure Front Door origin group IDs"
  value       = { for k, v in azurerm_cdn_frontdoor_origin_group.origin_groups : k => v.id }
}

output "origin_ids" {
  description = "Map of origin keys to Azure Front Door origin IDs"
  value       = { for k, v in azurerm_cdn_frontdoor_origin.origins : k => v.id }
}

output "waf_policy_ids" {
  description = "Map of profile keys to WAF policy IDs"
  value       = { for k, v in azurerm_cdn_frontdoor_firewall_policy.waf : k => v.id }
}

output "custom_domain_ids" {
  description = "Map of custom domain keys to Azure Front Door custom domain IDs"
  value       = { for k, v in azurerm_cdn_frontdoor_custom_domain.custom_domains : k => v.id }
}

output "custom_domain_validation_tokens" {
  description = "Map of custom domain keys to validation tokens for DNS TXT records"
  value       = { for k, v in azurerm_cdn_frontdoor_custom_domain.custom_domains : k => v.validation_token }
}
