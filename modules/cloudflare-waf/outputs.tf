output "security_level_applied" {
  description = "Confirmation that security level settings were applied"
  value       = { for k, v in cloudflare_zone_setting.security_level : k => v.value }
}
