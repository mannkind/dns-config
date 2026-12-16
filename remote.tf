variable "state_passphrase" {
  description = "Encrypts state and plans before they leave this machine. Losing it loses the state."
  type        = string
  sensitive   = true
}

terraform {
  # Cloudflare R2 through the S3 API. The dns-config profile supplies the R2
  # keys (~/.aws/credentials) and the account's R2 endpoint_url (~/.aws/config).
  backend "s3" {
    bucket  = "dns-config-state"
    key     = "terraform.tfstate"
    region  = "auto"
    profile = "dns-config"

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

    state {
      method   = method.aes_gcm.state
      enforced = true
    }

    plan {
      method   = method.aes_gcm.state
      enforced = true
    }
  }
}
