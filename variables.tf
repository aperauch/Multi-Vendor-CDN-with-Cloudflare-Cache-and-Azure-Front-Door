################################################################################
# Provider Authentication
################################################################################

variable "cloudflare_api_token" {
  description = "Cloudflare API token with permissions for DNS, WAF, and zone management"
  type        = string
  sensitive   = true
}

variable "cloudflare_account_id" {
  description = "Cloudflare account ID"
  type        = string
}

variable "azure_subscription_id" {
  description = "Azure subscription ID"
  type        = string
}

variable "azure_tenant_id" {
  description = "Azure tenant ID"
  type        = string
}

################################################################################
# Feature Flags
################################################################################

variable "enable_cloudflare_waf" {
  description = "Enable Cloudflare WAF module (requires Zone Settings:Edit permission)"
  type        = bool
  default     = true
}

variable "enable_cloudflare_rules" {
  description = "Enable Cloudflare Rules module (requires Zone Settings:Edit permission)"
  type        = bool
  default     = true
}

variable "enable_split_delegation" {
  description = "Enable split delegation NS records between Cloudflare and Azure DNS"
  type        = bool
  default     = false
}

variable "enable_advanced_certificates" {
  description = "Enable Cloudflare Advanced Certificates (wildcard, Google Trust Services, 90-day validity)"
  type        = bool
  default     = false
}

variable "enable_origin_rules" {
  description = "Enable Cloudflare Origin Rules for host header mapping in multi-CDN architecture (replaces SSL for SaaS Custom Hostnames — no paid add-on required)"
  type        = bool
  default     = false
}

variable "origin_rules" {
  description = "Origin Rules for multi-CDN host header mapping — rewrites DNS resolution and Host header for traffic routed via ATM/CF LB to proxied Cloudflare entry points"
  type = map(object({
    zone_key          = string
    public_hostname   = string
    origin_hostname   = string
    description       = optional(string)
    enabled           = optional(bool, true)
  }))
  default = {}
}

variable "azure_dns_records" {
  description = "DNS records for Azure DNS (typically point to AFD for DNS failover)"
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
  default = {}
}

################################################################################
# Environment Configuration
################################################################################

variable "environment" {
  description = "Environment name (e.g., dev, staging, prod)"
  type        = string
  default     = "dev"

  validation {
    condition     = contains(["dev", "staging", "prod"], var.environment)
    error_message = "Environment must be one of: dev, staging, prod."
  }
}

variable "project_name" {
  description = "Project name used for resource naming"
  type        = string
  default     = "multi-vendor"
}

variable "azure_location" {
  description = "Azure region for resources"
  type        = string
  default     = "eastus2"
}

variable "tags" {
  description = "Common tags applied to all Azure resources"
  type        = map(string)
  default     = {}
}

################################################################################
# DNS Configuration
################################################################################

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
  default = {}
}

variable "dns_records" {
  description = "Map of DNS records to create in both Cloudflare and Azure DNS"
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
  default = {}
}

################################################################################
# Traffic Manager Configuration
################################################################################

variable "traffic_manager_enabled" {
  description = "Enable Azure Traffic Manager for CDN failover"
  type        = bool
  default     = true
}

variable "traffic_manager_profiles" {
  description = "Map of Traffic Manager profiles"
  type = map(object({
    routing_method                  = optional(string, "Priority")
    dns_ttl                         = optional(number, 60)
    monitor_protocol                = optional(string, "HTTPS")
    monitor_port                    = optional(number, 443)
    monitor_path                    = optional(string, "/health")
    monitor_interval_in_seconds     = optional(number, 30)
    monitor_timeout_in_seconds      = optional(number, 10)
    monitor_tolerated_failures      = optional(number, 3)
    traffic_view_enabled            = optional(bool, true)
    max_return                      = optional(number, 1)
    expected_status_code_ranges     = optional(list(string), ["200-299"])
    custom_headers                  = optional(map(string), {})
  }))
  default = {}
}

variable "traffic_manager_endpoints" {
  description = "Map of Traffic Manager endpoints"
  type = map(object({
    profile_key       = string
    type              = string
    target            = string
    priority          = optional(number)
    weight            = optional(number)
    endpoint_location = optional(string)
    enabled           = optional(bool, true)
    custom_headers    = optional(map(string), {})
  }))
  default = {}
}

################################################################################
# Azure Front Door Configuration
################################################################################

variable "front_door_enabled" {
  description = "Enable Azure Front Door as CDN failover"
  type        = bool
  default     = true
}

variable "front_door_profiles" {
  description = "Map of Azure Front Door profiles"
  type = map(object({
    sku_name                 = optional(string, "Premium_AzureFrontDoor")
    response_timeout_seconds = optional(number, 120)
  }))
  default = {}
}

variable "front_door_endpoints" {
  description = "Map of Azure Front Door endpoints"
  type = map(object({
    profile_key = string
    enabled     = optional(bool, true)
  }))
  default = {}
}

variable "front_door_origin_groups" {
  description = "Map of Azure Front Door origin groups"
  type = map(object({
    profile_key                                      = string
    session_affinity_enabled                         = optional(bool, false)
    restore_traffic_time_to_healed_or_new_endpoint   = optional(number, 10)
    health_probe_interval_in_seconds                 = optional(number, 30)
    health_probe_path                                = optional(string, "/health")
    health_probe_protocol                            = optional(string, "Https")
    health_probe_request_type                        = optional(string, "HEAD")
    load_balancing_additional_latency_in_milliseconds = optional(number, 50)
    load_balancing_sample_size                       = optional(number, 4)
    load_balancing_successful_samples_required       = optional(number, 3)
  }))
  default = {}
}

variable "front_door_origins" {
  description = "Map of Azure Front Door origins"
  type = map(object({
    origin_group_key               = string
    host_name                      = string
    certificate_name_check_enabled = optional(bool, true)
    enabled                        = optional(bool, true)
    http_port                      = optional(number, 80)
    https_port                     = optional(number, 443)
    origin_host_header             = optional(string)
    priority                       = optional(number, 1)
    weight                         = optional(number, 1000)
  }))
  default = {}
}

variable "front_door_routes" {
  description = "Map of Azure Front Door routes"
  type = map(object({
    endpoint_key           = string
    origin_group_key       = string
    origin_keys            = list(string)
    custom_domain_keys     = optional(list(string), [])
    patterns_to_match      = optional(list(string), ["/*"])
    supported_protocols    = optional(list(string), ["Http", "Https"])
    forwarding_protocol    = optional(string, "HttpsOnly")
    https_redirect_enabled = optional(bool, true)
    link_to_default_domain = optional(bool, true)
    cache_enabled          = optional(bool, true)
    cache_query_string_caching_behavior = optional(string, "UseQueryString")
    cache_compression_enabled           = optional(bool, true)
    cache_content_types_to_compress     = optional(list(string), [
      "application/javascript",
      "application/json",
      "application/xml",
      "text/css",
      "text/html",
      "text/javascript",
      "text/plain",
      "text/xml"
    ])
  }))
  default = {}
}

variable "front_door_custom_domains" {
  description = "Map of Azure Front Door custom domains for SSL termination"
  type = map(object({
    profile_key = string
    host_name   = string
    route_key   = optional(string)
    tls = optional(object({
      certificate_type = optional(string, "ManagedCertificate")
    }), {})
  }))
  default = {}
}

################################################################################
# Cloudflare WAF Configuration
################################################################################

variable "waf_custom_rules" {
  description = "Map of custom WAF rules for Cloudflare"
  type = map(object({
    zone_key    = string
    description = optional(string)
    expression  = string
    action      = string
    enabled     = optional(bool, true)
  }))
  default = {}
}

variable "waf_managed_rulesets" {
  description = "Cloudflare managed rulesets to enable per zone"
  type = map(object({
    zone_key = string
    rulesets = list(object({
      id      = string
      enabled = optional(bool, true)
      overrides = optional(list(object({
        rules = optional(list(object({
          id      = string
          action  = optional(string)
          enabled = optional(bool)
        })), [])
        categories = optional(list(object({
          category = string
          action   = optional(string)
          enabled  = optional(bool)
        })), [])
      })), [])
    }))
  }))
  default = {}
}

variable "rate_limiting_rules" {
  description = "Map of advanced rate limiting rules"
  type = map(object({
    zone_key            = string
    description         = optional(string)
    expression          = string
    action              = string
    enabled             = optional(bool, true)
    characteristics     = list(string)
    period              = number
    requests_per_period = number
    mitigation_timeout  = number
  }))
  default = {}
}

################################################################################
# Cloudflare Cache Rules Configuration
################################################################################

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
            include       = optional(list(string))
            check_presence = optional(list(string))
          }))
          cookie = optional(object({
            include       = optional(list(string))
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
      serve_stale  = optional(object({
        disable_stale_while_updating = optional(bool)
      }))
      respect_strong_etags = optional(bool)
      origin_error_page_passthru = optional(bool)
    })
  }))
  default = {}
}

################################################################################
# Cloudflare Redirect Rules Configuration
################################################################################

variable "redirect_rules" {
  description = "Map of Cloudflare redirect rules"
  type = map(object({
    zone_key           = string
    expression         = string
    description        = optional(string)
    target_url_type    = string
    target_url         = string
    status_code        = optional(number, 301)
    preserve_query_string = optional(bool, true)
  }))
  default = {}
}

################################################################################
# Cloudflare Page Rules Configuration (Legacy - consider using Rules instead)
################################################################################

variable "page_rules" {
  description = "Map of Cloudflare page rules (legacy)"
  type = map(object({
    zone_key = string
    target   = string
    priority = optional(number, 1)
    status   = optional(string, "active")
    actions = object({
      always_use_https         = optional(bool)
      automatic_https_rewrites = optional(string)
      browser_cache_ttl        = optional(number)
      browser_check            = optional(string)
      bypass_cache_on_cookie   = optional(string)
      cache_by_device_type     = optional(string)
      cache_deception_armor    = optional(string)
      cache_level              = optional(string)
      cache_on_cookie          = optional(string)
      disable_apps             = optional(bool)
      disable_performance      = optional(bool)
      disable_railgun          = optional(bool)
      disable_security         = optional(bool)
      disable_zaraz            = optional(bool)
      edge_cache_ttl           = optional(number)
      email_obfuscation        = optional(string)
      explicit_cache_control   = optional(string)
      forwarding_url = optional(object({
        url         = string
        status_code = number
      }))
      host_header_override     = optional(string)
      ip_geolocation           = optional(string)
      mirage                   = optional(string)
      opportunistic_encryption = optional(string)
      origin_error_page_pass_thru = optional(string)
      polish                   = optional(string)
      resolve_override         = optional(string)
      respect_strong_etag      = optional(string)
      response_buffering       = optional(string)
      rocket_loader            = optional(string)
      security_level           = optional(string)
      server_side_exclude      = optional(string)
      sort_query_string_for_cache = optional(string)
      ssl                      = optional(string)
      true_client_ip_header    = optional(string)
      waf                      = optional(string)
    })
  }))
  default = {}
}
