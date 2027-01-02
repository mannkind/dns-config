# Created in the dashboard in 2024 with one US/GB country block, which the
# first rule below replaces.
import {
  to = cloudflare_ruleset.brewer_pw_waf_custom
  id = "zone/${nonsensitive(var.cloudflare_zoneid_brewer_pw)}/2a611aac2ac9402e9889f540cdd53b36"
}

# Same country block and suspicious-source challenge as thenullpointer.net.
resource "cloudflare_ruleset" "brewer_pw_waf_custom" {
  zone_id = var.cloudflare_zoneid_brewer_pw
  name    = "default"
  kind    = "zone"
  phase   = "http_request_firewall_custom"

  rules {
    action      = "block"
    expression  = local.allowed_countries_expr
    description = "USA & Friends"
    enabled     = true
  }

  rules {
    action = "managed_challenge"
    expression = format(
      "(http.host in {%s}) and %s",
      join(" ", formatlist("%q", local.challenged_hosts["brewer.pw"])),
      local.challenge_suspect_expr,
    )
    description = "Challenge suspicious traffic to tunnel-fronted hostnames"
    enabled     = true
  }
}
