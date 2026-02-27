variable "resource_group_name" {
  description = "Name of the Azure resource group"
  type        = string
}

variable "resource_prefix" {
  description = "Prefix for resource naming"
  type        = string
}

variable "profiles" {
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
}

variable "endpoints" {
  description = "Map of Traffic Manager endpoints"
  type = map(object({
    profile_key       = string
    type              = string
    target            = string
    priority          = optional(number, 1)
    weight            = optional(number, 1)
    endpoint_location = optional(string, "eastus")
    enabled           = optional(bool, true)
    custom_headers    = optional(map(string), {})
  }))
}

variable "tags" {
  description = "Tags to apply to resources"
  type        = map(string)
  default     = {}
}
