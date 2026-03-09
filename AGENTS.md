# AI Agent Instructions for Terraform Project

## Project Overview

This is a **multi-vendor CDN/WAF infrastructure** project managed with Terraform. It provisions and configures resources across **Cloudflare** and **Azure** to deliver a resilient, failover-capable architecture.

**Architecture:** Cloudflare (primary CDN/WAF) + Azure Front Door (failover CDN) with Azure Traffic Manager or Cloudflare Load Balancer for DNS-based traffic steering.

## Technology Stack

| Component | Version Constraint | Purpose |
|-----------|-------------------|---------|
| Terraform | >= 1.9.0 | Infrastructure as Code |
| Cloudflare Provider | ~> 5.0 | DNS, WAF, Origin Rules, Certificates |
| Azure RM Provider | ~> 4.0 | Resource Groups, Front Door, Traffic Manager, DNS |
| Azure API Provider | ~> 2.0 | Azure API operations |

## Project Structure

```
Terraform/
  main.tf                  # Root module: resource group, module calls, origin rules, certs, SSL settings
  variables.tf             # All input variable declarations
  outputs.tf               # Output declarations
  providers.tf             # Provider configurations
  versions.tf              # Terraform and provider version constraints
  imports.tf               # Terraform import blocks
  terraform.tfvars         # Live variable values (SENSITIVE - never commit)
  terraform.tfvars.example # Example variable values (safe to commit)
  modules/
    cloudflare-dns/           # Cloudflare zone and DNS record management
    cloudflare-waf/           # Cloudflare WAF rules (custom, managed, rate limiting)
    cloudflare-rules/         # Cloudflare cache rules, redirect rules, page rules
    cloudflare-origin-rules/  # Cloudflare Origin Rules for host header mapping (multi-CDN)
    azure-dns/                # Azure DNS zone and record management
    azure-front-door/      # Azure Front Door profiles, endpoints, origins, routes, custom domains
    azure-traffic-manager/ # Azure Traffic Manager profiles and endpoints
```

## Key Architectural Decisions

### Host Header Mapping: Origin Rules (not Custom Hostnames)

This project uses **Cloudflare Origin Rules** to overwrite the DNS request resolution and Host header for traffic routed via ATM or CF LB. Origin Rules require no paid add-ons beyond the Cloudflare Enterprise plan.

**Do NOT use SSL for SaaS (Custom Hostnames)** unless explicitly requested. Custom Hostnames require the Cloudflare SSL for SaaS add-on, which is an expensive Enterprise subscription most customers will not have. If Custom Hostnames are needed, see the [Implementation Guide](../Shared/Wiki/Cloudflare-Azure-Multi-Vendor-Implementation-Guide.md) Section 8.2.

### Provider v5 Syntax

The Cloudflare provider v5 uses **attribute-based syntax** for `cloudflare_ruleset` resources. Rules are defined as a list of objects assigned to a `rules` attribute, NOT as nested HCL blocks or `dynamic` blocks.

Correct pattern:
```hcl
resource "cloudflare_ruleset" "example" {
  zone_id = var.zone_id
  name    = "Origin Rules"
  kind    = "zone"
  phase   = "http_request_origin"

  rules = [
    for rule in var.rules : {
      action = "route"
      action_parameters = {
        host_header = rule.origin_hostname
        origin = {
          host = rule.origin_hostname
        }
      }
      expression  = "(http.host eq \"${rule.public_hostname}\")"
      description = rule.description
      enabled     = rule.enabled
    }
  ]
}
```

### Split Delegation DNS

Both Cloudflare DNS and Azure DNS are authoritative for the same zones. Records are synchronized via Terraform. Split delegation is configured at the **domain registrar level**, not within zones.

### Feature Flags

Key boolean variables control which features are enabled:
- `enable_origin_rules` - Origin Rules for host header mapping (recommended)
- `enable_cloudflare_waf` - Cloudflare WAF module
- `enable_cloudflare_rules` - Cloudflare cache/redirect rules module
- `enable_split_delegation` - Azure NS records in Cloudflare zones
- `enable_advanced_certificates` - Cloudflare ACM wildcard certificates
- `traffic_manager_enabled` - Azure Traffic Manager module
- `front_door_enabled` - Azure Front Door module

## Coding Standards

- Use `################################################################################` comment blocks for section headers, matching the existing style in all `.tf` files.
- All Azure resources must include `local.common_tags` for tagging.
- Resource naming follows `${local.resource_prefix}-<resource>` pattern.
- Variables use `map(object({...}))` pattern with `optional()` defaults for extensibility.
- Zone SSL mode is always set to `full` (not `flexible`).
- Never hardcode API tokens, account IDs, or subscription IDs. Use variables with `sensitive = true`.
- Never commit `terraform.tfvars` or `*.tfstate` files (see `.gitignore`).

## Sensitive Files

The following files contain secrets and must NEVER be committed or displayed:
- `terraform.tfvars` (API tokens, account IDs)
- `terraform.tfstate` / `terraform.tfstate.backup` (full infrastructure state)
- `.env` files

## Related Documentation

- [Implementation Guide](../Shared/Wiki/Cloudflare-Azure-Multi-Vendor-Implementation-Guide.md) - Full architecture details, SSL/TLS, WAF parity, migration strategies
- [ATM Endurance Test Results](../Testing/ec2_logs/endurance_analysis_20260215_183323.md)
- [CF LB Endurance Test Results](../Testing/CF_LB_Test_Results/cflb_analysis_20260223_025122.md)
