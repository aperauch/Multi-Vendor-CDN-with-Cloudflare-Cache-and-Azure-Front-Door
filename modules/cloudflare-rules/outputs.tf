output "zone_settings_applied" {
  description = "Confirmation that zone settings were applied"
  value       = { for k, v in cloudflare_zone_setting.cache_level : k => "applied" }
}
