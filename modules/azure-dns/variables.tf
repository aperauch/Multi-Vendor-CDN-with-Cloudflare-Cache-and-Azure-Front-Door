variable "resource_group_name" {
  description = "Name of the Azure resource group"
  type        = string
}

variable "location" {
  description = "Azure region"
  type        = string
}

variable "zones" {
  description = "Map of DNS zones to manage"
  type = map(object({
    domain             = string
    cloudflare_enabled = optional(bool, true)
    azure_dns_enabled  = optional(bool, true)
    plan               = optional(string, "enterprise")
    jump_start         = optional(bool, false)
    paused             = optional(bool, false)
  }))
}

variable "dns_records" {
  description = "Map of DNS records to create"
  type = map(object({
    zone_key = string
    name     = string
    type     = string
    content  = optional(string)
    ttl      = optional(number, 300)
    proxied  = optional(bool, false)
    priority = optional(number)
    data = optional(object({
      algorithm      = optional(number)
      altitude       = optional(number)
      certificate    = optional(string)
      content        = optional(string)
      digest         = optional(string)
      digest_type    = optional(number)
      fingerprint    = optional(string)
      flags          = optional(string)
      key_tag        = optional(number)
      lat_degrees    = optional(number)
      lat_direction  = optional(string)
      lat_minutes    = optional(number)
      lat_seconds    = optional(number)
      long_degrees   = optional(number)
      long_direction = optional(string)
      long_minutes   = optional(number)
      long_seconds   = optional(number)
      matching_type  = optional(number)
      name           = optional(string)
      order          = optional(number)
      port           = optional(number)
      precision_horz = optional(number)
      precision_vert = optional(number)
      preference     = optional(number)
      priority       = optional(number)
      proto          = optional(string)
      protocol       = optional(number)
      public_key     = optional(string)
      regex          = optional(string)
      replacement    = optional(string)
      selector       = optional(number)
      service        = optional(string)
      size           = optional(number)
      tag            = optional(string)
      target         = optional(string)
      type           = optional(number)
      usage          = optional(number)
      value          = optional(string)
      weight         = optional(number)
    }))
  }))
}

variable "cloudflare_zone_ids" {
  description = "Map of zone keys to Cloudflare zone IDs (for reference)"
  type        = map(string)
  default     = {}
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
