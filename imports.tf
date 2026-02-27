################################################################################
# Terraform Import Blocks
# Used to import existing Cloudflare resources into Terraform state
################################################################################

# Import existing redirect ruleset for primary zone
import {
  to = module.cloudflare_rules[0].cloudflare_ruleset.redirect_rules["primary"]
  id = "zones/137f7a749b4bf1ecfde33af84e1475e8/8e3afbf637d148db8729d02380bcaf1c"
}
