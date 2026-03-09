output "ruleset_ids" {
  description = "Map of zone keys to origin rule ruleset IDs"
  value       = { for k, v in cloudflare_ruleset.origin_rules : k => v.id }
}
