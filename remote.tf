variable "state_passphrase" {
  description = "Encrypts state and plans before they leave this machine. Losing it loses the state."
  type        = string
  sensitive   = true
}

terraform {
  # Cloudflare R2 through the S3 API. Credentials come from AWS_ACCESS_KEY_ID
  # and AWS_SECRET_ACCESS_KEY, the endpoint from AWS_ENDPOINT_URL_S3.
  backend "s3" {
    bucket = "dns-config-state"
    key    = "terraform.tfstate"
    region = "auto"

    # R2 isn't AWS: skip the account, region and checksum calls it doesn't serve.
    skip_credentials_validation = true
    skip_metadata_api_check     = true
    skip_region_validation      = true
    skip_requesting_account_id  = true
    skip_s3_checksum            = true
    use_path_style              = true

    use_lockfile = true
  }

  encryption {
    key_provider "pbkdf2" "state" {
      passphrase = var.state_passphrase
    }

    method "aes_gcm" "state" {
      keys = key_provider.pbkdf2.state
    }

    # Reads the existing plaintext state once during the move to R2. After the
    # first encrypted write, remove it and set enforced = true on state and plan
    # (OpenTofu rejects enforced while an unencrypted method exists).
    method "unencrypted" "migrate" {}

    state {
      method = method.aes_gcm.state
      fallback {
        method = method.unencrypted.migrate
      }
    }

    plan {
      method = method.aes_gcm.state
    }
  }
}
