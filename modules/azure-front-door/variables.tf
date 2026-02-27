variable "resource_group_name" {
  description = "Name of the Azure resource group"
  type        = string
}

variable "resource_prefix" {
  description = "Prefix for resource naming"
  type        = string
}

variable "profiles" {
  description = "Map of Azure Front Door profiles"
  type = map(object({
    sku_name                 = optional(string, "Premium_AzureFrontDoor")
    response_timeout_seconds = optional(number, 120)
  }))
}

variable "endpoints" {
  description = "Map of Azure Front Door endpoints"
  type = map(object({
    profile_key = string
    enabled     = optional(bool, true)
  }))
}

variable "origin_groups" {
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
}

variable "origins" {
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
}

variable "routes" {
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
}

variable "custom_domains" {
  description = "Map of Azure Front Door custom domains"
  type = map(object({
    profile_key = string
    host_name   = string
    route_key   = optional(string)
    dns_zone_id = optional(string)
    tls = optional(object({
      certificate_type = optional(string, "ManagedCertificate")
    }), {})
  }))
  default = {}
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
