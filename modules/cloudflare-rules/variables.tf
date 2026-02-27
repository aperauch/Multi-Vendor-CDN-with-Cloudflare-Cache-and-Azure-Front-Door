variable "zone_ids" {
  description = "Map of zone keys to Cloudflare zone IDs"
  type        = map(string)
}

variable "cache_rules" {
  description = "Map of Cloudflare cache rules"
  type = map(object({
    zone_key    = string
    expression  = string
    description = optional(string)
    action = object({
      edge_ttl = optional(object({
        mode    = string
        default = optional(number)
      }))
      browser_ttl = optional(object({
        mode    = string
        default = optional(number)
      }))
      cache_key = optional(object({
        ignore_query_strings_order = optional(bool)
        cache_deception_armor      = optional(bool)
        custom_key = optional(object({
          query_string = optional(object({
            include = optional(list(string))
            exclude = optional(list(string))
          }))
          header = optional(object({
            include        = optional(list(string))
            check_presence = optional(list(string))
          }))
          cookie = optional(object({
            include        = optional(list(string))
            check_presence = optional(list(string))
          }))
          user = optional(object({
            device_type = optional(bool)
            geo         = optional(bool)
            lang        = optional(bool)
          }))
          host = optional(object({
            resolved = optional(bool)
          }))
        }))
      }))
      bypass_cache = optional(bool)
      serve_stale = optional(object({
        disable_stale_while_updating = optional(bool)
      }))
      respect_strong_etags       = optional(bool)
      origin_error_page_passthru = optional(bool)
    })
  }))
  default = {}
}

variable "redirect_rules" {
  description = "Map of Cloudflare redirect rules"
  type = map(object({
    zone_key              = string
    expression            = string
    description           = optional(string)
    target_url_type       = string
    target_url            = string
    status_code           = optional(number, 301)
    preserve_query_string = optional(bool, true)
  }))
  default = {}
}

variable "page_rules" {
  description = "Map of Cloudflare page rules (legacy)"
  type = map(object({
    zone_key = string
    target   = string
    priority = optional(number, 1)
    status   = optional(string, "active")
    actions = object({
      always_use_https            = optional(bool)
      automatic_https_rewrites    = optional(string)
      browser_cache_ttl           = optional(number)
      browser_check               = optional(string)
      bypass_cache_on_cookie      = optional(string)
      cache_by_device_type        = optional(string)
      cache_deception_armor       = optional(string)
      cache_level                 = optional(string)
      cache_on_cookie             = optional(string)
      disable_apps                = optional(bool)
      disable_performance         = optional(bool)
      disable_railgun             = optional(bool)
      disable_security            = optional(bool)
      disable_zaraz               = optional(bool)
      edge_cache_ttl              = optional(number)
      email_obfuscation           = optional(string)
      explicit_cache_control      = optional(string)
      forwarding_url = optional(object({
        url         = string
        status_code = number
      }))
      host_header_override        = optional(string)
      ip_geolocation              = optional(string)
      mirage                      = optional(string)
      opportunistic_encryption    = optional(string)
      origin_error_page_pass_thru = optional(string)
      polish                      = optional(string)
      resolve_override            = optional(string)
      respect_strong_etag         = optional(string)
      response_buffering          = optional(string)
      rocket_loader               = optional(string)
      security_level              = optional(string)
      server_side_exclude         = optional(string)
      sort_query_string_for_cache = optional(string)
      ssl                         = optional(string)
      true_client_ip_header       = optional(string)
      waf                         = optional(string)
    })
  }))
  default = {}
}
