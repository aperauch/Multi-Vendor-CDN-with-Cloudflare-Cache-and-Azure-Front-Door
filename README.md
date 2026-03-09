# Multi-Cloud Infrastructure - Terraform

This Terraform project manages multi-cloud CDN and DNS infrastructure across Cloudflare and Azure.

## Architecture Overview

```
┌─────────────────────────────────────────────────────────────────────────────┐
│                              DNS Resolution                                 │
├─────────────────────────────────────────────────────────────────────────────┤
│  Client → DNS Resolver → Cloudflare DNS ─┬─→ Traffic Manager → Cloudflare   │
│                        → Azure DNS ──────┘                   → Azure AFD    │
└─────────────────────────────────────────────────────────────────────────────┘
```

**Key Components:**
- **Cloudflare DNS + Azure DNS**: Dual-primary DNS (split delegation)
- **Azure Traffic Manager**: CDN failover routing (Priority-based)
- **Cloudflare CDN/WAF**: Primary CDN (Priority 1)
- **Azure Front Door**: Failover CDN (Priority 2)
- **Cloudflare Origin Rules**: Overwrites DNS resolution and Host header for ATM/CF LB-routed traffic (no paid add-on required)
- **Terraform**: Single source of truth for all configurations

> **Host Header Mapping:** This project uses **Origin Rules** to overwrite the DNS request resolution and Host header for traffic steered through ATM or CF LB. This ensures Cloudflare correctly routes requests to the origin when the incoming Host header (`www.example.com`) does not match the proxied entry point (`cf-www.example.com`). Alternatively, **Custom Hostnames** (SSL for SaaS) can be used for the same purpose, but this requires the **Cloudflare SSL for SaaS** add-on -- an expensive Enterprise subscription most customers will not have.

## Split Delegation

This project supports **dual-primary DNS** where both Cloudflare DNS and Azure DNS host authoritative records for the same zones. Records are synchronized via Terraform (no AXFR zone transfers).

### Configuring Split Delegation

Split delegation is configured at the **domain registrar level**, not within the DNS zones themselves. To enable:

1. Go to your domain registrar's DNS settings
2. Add nameservers from **both** providers:
   - Cloudflare NS (e.g., `blue.foundationdns.com`, `blue.foundationdns.net`)
   - Azure DNS NS (e.g., `ns1-02.azure-dns.com`, `ns2-02.azure-dns.net`)

> **Note:** In this example, `aperauch.dev` uses **Cloudflare as the domain registrar**. For customer implementations, the registrar will typically be a third party (e.g., GoDaddy, Namecheap, Route 53) where NS records for both Cloudflare and Azure DNS should be configured.

### Why Not Add NS Records Within Zones?

The `enable_split_delegation` variable exists in this project but is **disabled by default** because:
- Adding NS records at the zone apex (`@`) conflicts with other record types (CNAME for Traffic Manager)
- Azure DNS auto-creates NS records at the apex which cannot be replaced
- Split delegation is architecturally a registrar-level configuration

## Multi-CDN Architecture with Origin Rules

### The Host Header Problem

When using Azure Traffic Manager (ATM) or Cloudflare Load Balancer (CF LB) to steer traffic between multiple CDNs, a fundamental problem arises:

1. Public DNS records (e.g., `www.aperauch.dev`) point to the steering layer via DNS-only CNAMEs
2. The steering layer returns the target CDN's hostname (e.g., `cf-www.aperauch.dev` or `*.azurefd.net`)
3. **The client's HTTP Host header remains the original hostname** (`www.aperauch.dev`)
4. Cloudflare receives traffic on the proxied entry point but the Host header does not match

Without a host header mapping mechanism, this results in **redirect loops** or **origin routing errors** because the origin receives an unrecognized Host header.

### Solution: Cloudflare Origin Rules (Recommended)

An **Origin Rule** rewrites the DNS resolution and Host header for incoming requests, mapping the public hostname to the proxied Cloudflare entry point. No paid add-ons are required beyond the Cloudflare Enterprise plan.

```
Public hostname (DNS-only) --> ATM/CF LB --> Cloudflare Edge (cf-www proxied IP)
                                                   |
                                       Origin Rule matches Host header
                                                   |
                                       Rewrites DNS resolution + Host header
                                                   |
                                       Routes to origin server correctly
```

**Configuration in Terraform:**
```hcl
enable_origin_rules = true

origin_rules = {
  "www-primary" = {
    zone_key        = "primary"
    public_hostname = "www.aperauch.dev"
    origin_hostname = "cf-www.aperauch.dev"
    description     = "Rewrite www to cf-www for ATM/CF LB routed traffic"
  }
}
```

**Requirements:**
- Cloudflare Enterprise plan (no additional add-ons)
- A proxied DNS record for the origin entry point (e.g., `cf-www.aperauch.dev` --> origin IP)
- ACM or Universal SSL certificate coverage for the public hostname
- Zone SSL mode set to **Full** (not Flexible)

### Origin Rules vs. SSL for SaaS (Custom Hostnames)

This Terraform configuration uses **Origin Rules** instead of SSL for SaaS Custom Hostnames. Origin Rules are recommended because they require no paid add-ons. SSL for SaaS is an expensive Enterprise add-on that most customers will not have.

| Feature | Origin Rules (this config) | Custom Hostnames (alternative) |
|---------|---------------------------|-------------------------------|
| **Paid add-on required** | No | Yes (SSL for SaaS) |
| **TLS certificate handling** | Uses existing ACM/USSL | Provisions its own or uses existing |
| **DCV validation needed** | No | Only if using CH-issued certs |
| **Hostname verification** | No | Yes (TXT, HTTP, or CNAME) |
| **Zone apex restriction** | None | Cannot match the zone name |
| **Failover behavior** | Identical | Identical |

If the customer already has SSL for SaaS for other purposes (e.g., SaaS platforms), Custom Hostnames can be used as an alternative. See the [Implementation Guide](../Shared/Wiki/Cloudflare-Azure-Multi-Vendor-Implementation-Guide.md) Section 8.2 for details on both approaches.

### Azure Front Door Requirements

For AFD to work as a failover CDN, several Azure-specific configurations are required:

#### 1. Custom Domains with SSL Certificates

AFD's default domain (`*.azurefd.net`) cannot serve traffic for your custom hostnames. You **must** create custom domains:

```hcl
front_door_custom_domains = {
  "www.aperauch.dev" = {
    profile_key = "main"
    host_name   = "www.aperauch.dev"
  }
}
```

Without custom domains, clients will see **`ERR_CERT_COMMON_NAME_INVALID`** because the AFD certificate is for `*.azurefd.net`, not your hostname.

#### 2. DNS TXT Validation Records

AFD requires domain ownership validation via DNS TXT records. After creating custom domains, retrieve the validation tokens:

```bash
# Get validation token from Terraform output or Azure CLI
az afd custom-domain show \
  --resource-group <RG> \
  --profile-name <PROFILE> \
  --custom-domain-name <NAME> \
  --query "validationProperties.validationToken"
```

Add TXT records to your DNS:
```hcl
dns_records = {
  "afd-validation-www" = {
    zone_key = "primary"
    name     = "_dnsauth.www"
    type     = "TXT"
    content  = "<validation_token>"
    ttl      = 300
    proxied  = false
  }
}
```

#### 3. Route Association

Custom domains must be explicitly associated with AFD routes:

```hcl
front_door_routes = {
  "www" = {
    endpoint_key       = "www"
    origin_group_key   = "default"
    origin_keys        = ["origin1"]
    custom_domain_keys = ["www.aperauch.dev"]  # Link custom domain to route
    # ...
  }
}
```

#### 4. Certificate Deployment Time

Azure-managed certificates can take **15-30 minutes** to fully deploy across all AFD edge nodes. During this time:
- `deploymentStatus` may show `InProgress`
- Custom domain requests may return 404
- The default `*.azurefd.net` domain will work before custom domains

Monitor deployment status:
```bash
az afd custom-domain show \
  --resource-group <RG> \
  --profile-name <PROFILE> \
  --custom-domain-name <NAME> \
  --query "{name:name, deploymentStatus:deploymentStatus, validationState:domainValidationState}"
```

#### 5. Origin Configuration

AFD origins should point to a dedicated DNS record (not a Cloudflare-proxied record):

```hcl
# DNS record for AFD origin (DNS-only, not proxied)
"afd-origin" = {
  zone_key = "primary"
  name     = "afd-origin"
  type     = "A"
  content  = "3.146.65.145"  # Origin server IP
  proxied  = false
}

# AFD origin configuration
front_door_origins = {
  "origin1" = {
    origin_group_key   = "default"
    host_name          = "afd-origin.aperauch.dev"
    origin_host_header = "afd-origin.aperauch.dev"
  }
}
```

### ATM Health Probes for AFD

ATM health probes check the AFD default domain (`*.azurefd.net`) by default, which returns **404** because AFD routes are configured for custom domains. Fix this by adding a **Host header** to AFD endpoints:

```hcl
traffic_manager_endpoints = {
  "www-afd" = {
    profile_key       = "www"
    type              = "external"
    target            = "multi-vendor-dev-www.azurefd.net"
    priority          = 2
    custom_headers    = { host = "www.aperauch.dev" }  # Required for health probes
  }
}
```

### ATM Health Probe Tuning for Faster Failure Detection

ATM probes from **multiple Azure regions** simultaneously. Tune these settings for faster detection:

```hcl
resource "azurerm_traffic_manager_profile" "main" {
  # ...
  monitor_config {
    protocol                     = "HTTPS"
    port                         = 443
    path                         = "/health"
    interval_in_seconds          = 10    # Fast probing (10s vs 30s default)
    timeout_in_seconds           = 5     # Quick timeout
    tolerated_number_of_failures = 1     # Failover after 1 failure (stricter)
  }
}
```

| Setting | Default | Recommended | Impact |
|---------|---------|-------------|--------|
| `interval_in_seconds` | 30 | 10 | Faster detection (additional cost for fast probing) |
| `timeout_in_seconds` | 10 | 5 | Don't wait for unresponsive edge |
| `tolerated_number_of_failures` | 3 | 1-2 | More aggressive failover |

### ATM Health Probe Limitations

ATM health probes **cannot inspect response headers** - they only evaluate:
- HTTP status codes (configurable expected ranges)
- TCP connectivity
- Response timeout

This means ATM cannot directly verify that traffic passed through Cloudflare or AFD by checking for `CF-Ray` or `X-Azure-Ref` headers.

### Failure Detection by Failure Type

| Failure Type | ATM Detection | Notes |
|--------------|---------------|-------|
| **Total CF outage** | Yes | All probes fail, failover triggered |
| **Regional CF outage** | Partial | Only detected if ATM probes from affected region |
| **Single PoP failure** | Unlikely | ATM may not probe from that PoP's region |
| **CF Proxy disabled** | No | Origin responds healthy, ATM sees 200 OK |

### Closing Detection Gaps

ATM's multi-region probing catches most real outages, but for comprehensive monitoring consider:

1. **Cloudflare Health Checks + Webhooks**: CF monitors its own edge; on failure, webhook triggers Azure automation to disable ATM endpoint

2. **Third-party synthetic monitoring** (Catchpoint, Datadog Synthetics, ThousandEyes): Monitors from dozens of global locations, triggers automation on detection

3. **Accept the limitation**: ATM catches most production outages; partial regional issues may require manual intervention

## Testing Failover

### Check ATM Endpoint Status

View the current status of ATM endpoints:

```bash
# Check endpoint status
az network traffic-manager endpoint show \
  --resource-group <RESOURCE_GROUP> \
  --profile-name <PROFILE_NAME> \
  --name <ENDPOINT_NAME>-cloudflare \
  --type externalEndpoints \
  --query "{name:name, endpointStatus:endpointStatus, endpointMonitorStatus:endpointMonitorStatus}"
```

**Example:**
```bash
# Check www-cloudflare endpoint
az network traffic-manager endpoint show \
  --resource-group multi-vendor-dev-rg \
  --profile-name multi-vendor-dev-www-tm \
  --name www-cloudflare \
  --type externalEndpoints \
  --query "{name:name, endpointStatus:endpointStatus, endpointMonitorStatus:endpointMonitorStatus}"

# Check api-cloudflare endpoint
az network traffic-manager endpoint show \
  --resource-group multi-vendor-dev-rg \
  --profile-name multi-vendor-dev-api-tm \
  --name api-cloudflare \
  --type externalEndpoints \
  --query "{name:name, endpointStatus:endpointStatus, endpointMonitorStatus:endpointMonitorStatus}"
```

**Status values:**
- `endpointStatus`: `Enabled` or `Disabled` (administrative state)
- `endpointMonitorStatus`: `Online`, `Degraded`, `CheckingEndpoint`, or `Stopped` (health probe result)

### Manual Failover via Azure CLI

Disable the primary (Cloudflare) endpoint to force failover to AFD:

```bash
# Disable Cloudflare endpoint
az network traffic-manager endpoint update \
  --resource-group <RESOURCE_GROUP> \
  --profile-name <PROFILE_NAME> \
  --name <ENDPOINT_NAME>-cloudflare \
  --type externalEndpoints \
  --endpoint-status Disabled

# Re-enable after testing
az network traffic-manager endpoint update \
  --resource-group <RESOURCE_GROUP> \
  --profile-name <PROFILE_NAME> \
  --name <ENDPOINT_NAME>-cloudflare \
  --type externalEndpoints \
  --endpoint-status Enabled
```

**Example:**
```bash
# Disable www-cloudflare endpoint
az network traffic-manager endpoint update \
  --resource-group multi-vendor-dev-rg \
  --profile-name multi-vendor-dev-www-tm \
  --name www-cloudflare \
  --type externalEndpoints \
  --endpoint-status Disabled
```

### Manual Failover via Azure Portal

1. Navigate to **Azure Portal** → **Traffic Manager profiles**
2. Select your profile (e.g., `multi-vendor-dev-www-tm`)
3. Click **Endpoints** in the left menu
4. Select the Cloudflare endpoint
5. Set **Status** to **Disabled**
6. Click **Save**

### Verifying Failover

```bash
# Check which CDN is serving traffic (look for cf-ray vs x-azure-ref headers)
curl -I https://www.aperauch.dev

# Cloudflare response includes:
#   cf-ray: xxx
#   server: cloudflare

# AFD response includes:
#   x-azure-ref: xxx
#   x-cache: xxx
```

### DNS TTL and Failover Delay

**Important:** DNS TTLs affect failover timing for clients.

| Component | Default TTL | Impact |
|-----------|-------------|--------|
| Cloudflare CNAME → ATM | 300s (5 min) | Client caches CNAME target |
| ATM → CDN endpoint | 60s | Client caches resolved IP |

**Worst-case failover delay:** Sum of all TTLs in the chain (up to ~6 minutes with defaults).

Clients that recently resolved DNS will continue hitting the old CDN until their cached records expire. To minimize failover delay:

1. **ATM TTL** is set to **60 seconds** (minimum recommended for production)
2. Lower Cloudflare CNAME TTLs if faster failover is critical
3. Note: Very low TTLs increase DNS query load and costs

**To check current ATM TTL:**
```bash
az network traffic-manager profile show \
  --resource-group <RESOURCE_GROUP> \
  --name <PROFILE_NAME> \
  --query "dnsConfig.ttl"
```

## Certificate Management

### Cloudflare Advanced Certificates

This project includes support for **Cloudflare Advanced Certificates** with:
- Wildcard coverage (`*.domain.com` + `domain.com`)
- Google Trust Services CA
- 90-day validity
- TXT validation (automated via DNS control)

**Requirements:**
1. **Advanced Certificate Manager add-on** (paid Cloudflare feature)
2. API token with **SSL and Certificates Write** permission

To enable, set in `terraform.tfvars`:
```hcl
enable_advanced_certificates = true
```

### Azure Front Door Certificates

AFD endpoints use **AFD-managed certificates** for their default `.azurefd.net` hostnames (free, automatic).

For custom domains on AFD, use `azurerm_cdn_frontdoor_custom_domain` with:
```hcl
tls {
  certificate_type    = "ManagedCertificate"  # Free AFD-managed cert
  minimum_tls_version = "TLS12"
}
```

> **Note:** Custom domain certificates on AFD require DNS validation via CNAME or TXT record.

## Prerequisites

- Terraform >= 1.9.0
- Cloudflare API Token with **Zone** permissions:
  - DNS Settings: Edit
  - Single Redirect: Edit
  - Cache Rules: Edit
  - Transform Rules: Edit
  - Bot Management: Edit
  - Zone WAF: Edit
  - Zone Settings: Edit
  - Zone: Edit
  - SSL and Certificates: Edit
  - Firewall Services: Edit
  - DNS: Edit
- Azure credentials with permissions:
  - Resource Group: Contributor
  - DNS Zone: DNS Zone Contributor
  - Traffic Manager: Traffic Manager Contributor
  - Front Door: CDN Profile Contributor

## Quick Start

1. **Clone and configure:**
   ```bash
   cd Terraform
   cp terraform.tfvars.example terraform.tfvars
   # Edit terraform.tfvars with your values
   ```

2. **Initialize Terraform:**
   ```bash
   terraform init
   ```

3. **Plan changes:**
   ```bash
   terraform plan
   ```

4. **Apply changes:**
   ```bash
   terraform apply
   ```

## Project Structure

```
Terraform/
├── main.tf                    # Root module - orchestrates all resources
├── variables.tf               # Input variable definitions
├── outputs.tf                 # Output definitions
├── providers.tf               # Provider configurations
├── versions.tf                # Terraform and provider version constraints
├── terraform.tfvars.example   # Example variable values
├── .gitignore                 # Git ignore rules
├── README.md                  # This file
└── modules/
    ├── cloudflare-dns/        # Cloudflare zones and DNS records
    ├── azure-dns/             # Azure DNS zones and records
    ├── azure-traffic-manager/ # Azure Traffic Manager profiles/endpoints
    ├── azure-front-door/      # Azure Front Door profiles/routes/origins
    ├── cloudflare-waf/        # Cloudflare security settings
    └── cloudflare-rules/      # Cloudflare cache and zone settings
```

## Modules

### cloudflare-dns
Manages Cloudflare DNS zones and records.

| Resource | Description |
|----------|-------------|
| `cloudflare_zone` | DNS zones |
| `cloudflare_dns_record` | DNS records (A, AAAA, CNAME, MX, TXT, etc.) |

### azure-dns
Manages Azure DNS zones and records (synchronized with Cloudflare).

| Resource | Description |
|----------|-------------|
| `azurerm_dns_zone` | DNS zones |
| `azurerm_dns_*_record` | DNS records by type |

### azure-traffic-manager
Manages Azure Traffic Manager for CDN failover.

| Resource | Description |
|----------|-------------|
| `azurerm_traffic_manager_profile` | Traffic Manager profiles |
| `azurerm_traffic_manager_external_endpoint` | External endpoints (Cloudflare) |
| `azurerm_traffic_manager_azure_endpoint` | Azure endpoints (AFD) |

### azure-front-door
Manages Azure Front Door as failover CDN.

| Resource | Description |
|----------|-------------|
| `azurerm_cdn_frontdoor_profile` | Front Door profiles |
| `azurerm_cdn_frontdoor_endpoint` | Endpoints |
| `azurerm_cdn_frontdoor_origin_group` | Origin groups |
| `azurerm_cdn_frontdoor_origin` | Origins |
| `azurerm_cdn_frontdoor_route` | Routes |
| `azurerm_cdn_frontdoor_firewall_policy` | WAF policies |

### cloudflare-waf
Manages Cloudflare security settings.

### cloudflare-rules
Manages Cloudflare zone settings (cache, HTTPS, TLS).

## Configuration

### Authentication

**Cloudflare:**
```hcl
cloudflare_api_token  = "your-api-token"
cloudflare_account_id = "your-account-id"
```

**Azure:**
```hcl
azure_subscription_id = "your-subscription-id"
azure_tenant_id       = "your-tenant-id"
```

Azure authentication uses the default credential chain (CLI, env vars, managed identity).

### DNS Records

Records are automatically synchronized to both Cloudflare and Azure DNS:

```hcl
dns_records = {
  "www" = {
    zone_key = "primary"
    name     = "www"
    type     = "CNAME"
    content  = "multi-vendor-dev.trafficmanager.net"
    ttl      = 300
    proxied  = false  # Set false for Traffic Manager CNAMEs
  }
}
```

### Traffic Manager

Configure CDN failover with priority-based routing:

```hcl
traffic_manager_profiles = {
  "cdn" = {
    routing_method = "Priority"
    dns_ttl        = 60
    monitor_path   = "/health"
  }
}

traffic_manager_endpoints = {
  "cloudflare-primary" = {
    profile_key = "cdn"
    type        = "external"
    target      = "example.com.cdn.cloudflare.net"
    priority    = 1
  }
  "afd-failover" = {
    profile_key = "cdn"
    type        = "external"
    target      = "multi-vendor-dev-www.azurefd.net"
    priority    = 2
  }
}
```

## Outputs

After applying, Terraform outputs:
- Cloudflare zone IDs and nameservers
- Azure DNS zone IDs and nameservers
- Traffic Manager profile FQDNs
- Azure Front Door endpoint hostnames

```bash
terraform output dns_configuration_summary
```

## Best Practices

1. **State Management**: Use remote state (Azure Storage, Terraform Cloud)
2. **Workspaces**: Use workspaces for dev/staging/prod environments
3. **Variables**: Never hardcode sensitive values; use tfvars or environment variables
4. **Planning**: Always run `terraform plan` before `terraform apply`
5. **Versioning**: Pin provider versions in `versions.tf`

## Importing Existing Resources

If your Cloudflare zones already exist, import them before running `terraform apply`:

### Find Zone IDs

```bash
# Via Cloudflare Dashboard: Select Zone > Overview > Zone ID (right sidebar)
# Or via API:
curl -s "https://api.cloudflare.com/client/v4/zones" \
  -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" | jq '.result[] | {name, id}'
```

### Import Zones

```bash
# Import primary zone
terraform import 'module.cloudflare_dns.cloudflare_zone.zones["primary"]' <ZONE_ID>

# Import secondary zone
terraform import 'module.cloudflare_dns.cloudflare_zone.zones["secondary"]' <ZONE_ID>
```

### Import DNS Records

```bash
# Find record IDs
curl -s "https://api.cloudflare.com/client/v4/zones/<ZONE_ID>/dns_records" \
  -H "Authorization: Bearer $CLOUDFLARE_API_TOKEN" | jq '.result[] | {name, type, id}'

# Import a record (format: zone_id/record_id)
terraform import 'module.cloudflare_dns.cloudflare_dns_record.records["www"]' <ZONE_ID>/<RECORD_ID>
```

## Troubleshooting

### Common Issues

**Cloudflare API errors:**
- Verify API token permissions
- Check account ID is correct

**Azure authentication:**
- Run `az login` for CLI authentication
- Verify subscription ID and tenant ID

**DNS propagation:**
- Allow up to TTL time for changes to propagate
- Use `dig` or online tools to verify

### Verifying ATM DNS Resolution with dig

Use the following `dig` commands to verify Azure Traffic Manager is routing correctly.

**Check ATM CNAME resolution (www.aperauch.dev → Traffic Manager):**
```bash
dig www.aperauch.dev CNAME +short
```
Expected output:
```
multi-vendor-dev-www.trafficmanager.net.
```

**Check which endpoint ATM is resolving to (Cloudflare or Azure Front Door):**
```bash
dig www.aperauch.dev +short
```

When **Cloudflare is active** (primary endpoint healthy):
```
multi-vendor-dev-www.trafficmanager.net.
cf-www.aperauch.dev.
104.18.32.7
```

When **Azure Front Door is active** (Cloudflare endpoint disabled/unhealthy):
```
multi-vendor-dev-www.trafficmanager.net.
multi-vendor-dev-www-ctejecarfwa3axfd.z01.azurefd.net.
13.107.246.45
```

**Verify Traffic Manager health probe status:**
```bash
az network traffic-manager endpoint show \
  --resource-group multi-vendor-dev-rg \
  --profile-name multi-vendor-dev-www-tm \
  --name www-cloudflare \
  --type externalEndpoints \
  --query "{name:name, status:endpointStatus, monitorStatus:endpointMonitorStatus}"
```
Expected output:
```json
{
  "name": "www-cloudflare",
  "status": "Enabled",
  "monitorStatus": "Online"
}
```

**Full DNS trace to see resolution path:**
```bash
dig www.aperauch.dev +trace
```

**Check apex domain resolution:**
```bash
dig aperauch.dev +short
```
Expected output (via ATM → Cloudflare):
```
multi-vendor-dev-apex.trafficmanager.net.
cf-apex.aperauch.dev.
104.18.32.7
```

### Verifying SSL Certificates with openssl

**Check which CDN certificate is being served:**
```bash
echo | openssl s_client -connect www.aperauch.dev:443 -servername www.aperauch.dev 2>/dev/null | openssl x509 -noout -issuer -subject -dates
```

When served by **Cloudflare**:
```
issuer=C=US, O=Google Trust Services, CN=WE1
subject=CN=aperauch.dev
notBefore=Jan 15 00:00:00 2026 GMT
notAfter=Apr 15 23:59:59 2026 GMT
```

When served by **Azure Front Door**:
```
issuer=C=US, O=Microsoft Corporation, CN=Microsoft Azure RSA TLS Issuing CA 04
subject=CN=*.azurefd.net
notBefore=Dec 10 00:00:00 2025 GMT
notAfter=Dec 05 23:59:59 2026 GMT
```

**View full certificate chain:**
```bash
echo | openssl s_client -connect www.aperauch.dev:443 -servername www.aperauch.dev -showcerts 2>/dev/null
```

**Check TLS version and cipher:**
```bash
echo | openssl s_client -connect www.aperauch.dev:443 -servername www.aperauch.dev 2>/dev/null | grep -E "Protocol|Cipher"
```
Expected output:
```
Protocol  : TLSv1.3
Cipher    : TLS_AES_256_GCM_SHA384
```

### Identifying CDN with curl Headers

**Check response headers to identify which CDN served the request:**
```bash
curl -sI https://www.aperauch.dev | grep -iE "cf-ray|x-azure-ref|server|x-cache"
```

When served by **Cloudflare** (primary):
```
server: cloudflare
cf-ray: 8a1b2c3d4e5f6g7h-IAD
```

When served by **Azure Front Door** (failover):
```
x-azure-ref: 20260211T175628Z-1788cd67658glskrhC1ATLbtu40000000gq000000000bqan
x-cache: TCP_HIT
```

**Full header inspection:**
```bash
curl -sI https://www.aperauch.dev
```

When via **Cloudflare**:
```
HTTP/2 200
date: Wed, 11 Feb 2026 17:56:28 GMT
content-type: text/html; charset=utf-8
cf-ray: 8a1b2c3d4e5f6g7h-IAD
cf-cache-status: DYNAMIC
server: cloudflare
```

When via **Azure Front Door**:
```
HTTP/2 200
date: Wed, 11 Feb 2026 17:56:28 GMT
content-type: text/html; charset=utf-8
x-azure-ref: 20260211T175628Z-1788cd67658glskrhC1ATLbtu40000000gq000000000bqan
x-cache: TCP_HIT
x-cache-info: L1_T2
```

**Test with verbose output (shows TLS handshake):**
```bash
curl -vI https://www.aperauch.dev 2>&1 | grep -E "issuer|subject|SSL connection"
```

## References

- [Cloudflare Terraform Provider](https://registry.terraform.io/providers/cloudflare/cloudflare/latest/docs)
- [Azure Terraform Provider](https://registry.terraform.io/providers/hashicorp/azurerm/latest/docs)
- [Terraform Best Practices](https://www.terraform.io/docs/cloud/guides/recommended-practices/index.html)
