variable "zone_ids" {
  description = "Map of zone keys to Cloudflare zone IDs"
  type        = map(string)
}

variable "origin_rules" {
  description = "Origin Rules for multi-CDN host header mapping - rewrites DNS resolution and Host header for traffic routed via ATM/CF LB to proxied Cloudflare entry points"
  type = map(object({
    zone_key        = string
    public_hostname = string
    origin_hostname = string
    description     = optional(string)
    enabled         = optional(bool, true)
  }))
  default = {}
}
