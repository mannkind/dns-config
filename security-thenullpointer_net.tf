locals {
  # Hosting ASNs: AWS, GCP, Azure, DigitalOcean, OVH, Hetzner, Vultr, Linode. Starter list.
  datacenter_asns = [16509, 14618, 15169, 8075, 14061, 16276, 24940, 20473, 63949]

  # Challenge only suspicious sources: high threat score or a datacenter ASN.
  # Shared by every zone's challenge rule.
  challenge_suspect_expr = format(
    "(cf.threat_score gt 10 or ip.src.asnum in {%s})",
    join(" ", [for a in local.datacenter_asns : tostring(a)]),
  )

  allowed_countries_expr = "(not ip.src.country in {\"US\" \"GB\" \"CA\"})"

  # Pocket ID's passkey and one-time-code sign-in endpoints.
  pocketid_login_expr = join(" and ", [
    "(http.host eq \"auth.thenullpointer.net\")",
    "(starts_with(http.request.uri.path, \"/api/webauthn/login\") or starts_with(http.request.uri.path, \"/api/one-time-access\"))",
  ])

  # Seerr's router ignores case, so without lower() /auth/Local gets through.
  seerr_unused_auth_expr = format(
    "(http.host eq \"plexrequests.thenullpointer.net\") and (%s)",
    join(" or ", [
      for route in ["jellyfin", "local", "reset-password"] :
      "starts_with(lower(http.request.uri.path), \"/api/v1/auth/${route}\")"
    ]),
  )
}

# Cloudflare allows one custom-firewall ruleset per zone and this resource owns
# every rule in it, so a rule missing here is a rule deleted in Cloudflare.
import {
  to = cloudflare_ruleset.thenullpointer_net_waf_custom
  id = "zone/${nonsensitive(var.cloudflare_zoneid_thenullpointer_net)}/f82d4da92e05432588173b5ba28699d9"
}

resource "cloudflare_ruleset" "thenullpointer_net_waf_custom" {
  zone_id = var.cloudflare_zoneid_thenullpointer_net
  name    = "default"
  kind    = "zone"
  phase   = "http_request_firewall_custom"

  # Predates Terraform. Blocks outright, so it must stay ahead of the challenge.
  rules {
    action      = "block"
    expression  = local.allowed_countries_expr
    description = "USA & Friends"
    enabled     = true
  }

  rules {
    action      = "block"
    expression  = local.seerr_unused_auth_expr
    description = "Seerr sign-in routes other than Plex"
    enabled     = true
  }

  rules {
    action = "managed_challenge"
    expression = format(
      "(http.host in {%s}) and %s",
      join(" ", formatlist("%q", local.challenged_hosts["thenullpointer.net"])),
      local.challenge_suspect_expr,
    )
    description = "Challenge suspicious traffic to tunnel-fronted hostnames"
    enabled     = true
  }
}

# A whole-host ceiling tripped on ordinary page loads, so this covers only
# sign-in, where repeated requests mean guessing.
resource "cloudflare_ruleset" "thenullpointer_net_ratelimit" {
  zone_id = var.cloudflare_zoneid_thenullpointer_net
  name    = "default"
  kind    = "zone"
  phase   = "http_ratelimit"

  rules {
    action      = "block"
    expression  = local.pocketid_login_expr
    description = "Per-IP ceiling on Pocket ID sign-in"
    enabled     = true

    ratelimit {
      # ip.src alone is Enterprise-only; every other plan must pair it with the
      # colo, which counts per datacenter rather than globally.
      characteristics = ["ip.src", "cf.colo.id"]
      # The zone plan only permits a 10s window and forces the block to last
      # the same 10s.
      period              = 10
      requests_per_period = 10
      mitigation_timeout  = 10
    }
  }
}
