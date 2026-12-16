# Old public names that now live behind Tailscale. Each host gets a proxied
# placeholder record (100:: discards anything that reaches it) so Cloudflare
# answers, and the redirect rule sends the browser to the private name.
locals {
  brewer_pw_redirects = {
    "birdnet-ranch" = "https://birdnet.ranch.thenullpointer.net"
  }
}

resource "cloudflare_record" "brewer_pw_redirect" {
  for_each = local.brewer_pw_redirects

  zone_id = var.cloudflare_zoneid_brewer_pw
  name    = each.key
  proxied = true
  type    = "AAAA"
  content = "100::"
}

resource "cloudflare_ruleset" "brewer_pw_redirects" {
  zone_id = var.cloudflare_zoneid_brewer_pw
  name    = "brewer.pw redirects"
  kind    = "zone"
  phase   = "http_request_dynamic_redirect"

  dynamic "rules" {
    for_each = local.brewer_pw_redirects
    content {
      description = "${rules.key}.brewer.pw -> ${rules.value}"
      expression  = "(http.host eq \"${rules.key}.brewer.pw\")"
      action      = "redirect"
      action_parameters {
        from_value {
          status_code           = 301
          preserve_query_string = true
          target_url {
            expression = "concat(\"${rules.value}\", http.request.uri.path)"
          }
        }
      }
    }
  }
}
